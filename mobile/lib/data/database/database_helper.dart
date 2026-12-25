import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/auth/domain/services/session_service.dart';
import '../session/token_store.dart';

// SQLite menyimpan metadata sesi saja. Token ada di penyimpanan aman
// (lihat TokenStore). getSession() tetap mengembalikan kunci 'token' agar
// pemanggil lama tidak perlu berubah.
class DatabaseHelper implements SessionStorage {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  // Bisa diganti pada pengujian.
  static TokenStore tokenStore = SecureTokenStore();

  static const int _schemaVersion = 3;

  static Database? _database;

  /// Dipanggil setiap kali sesi dihapus, mis. untuk membatalkan pengingat.
  void Function()? onSessionCleared;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDatabase();
    return _database!;
  }

  // Membuat atau membuka database lokal.
  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'absenkuy.db');

    return openDatabase(
      path,
      version: _schemaVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            token TEXT NOT NULL,
            user_id INTEGER NOT NULL,
            nama TEXT NOT NULL,
            email TEXT NOT NULL,
            expires_at TEXT,
            created_at TEXT NOT NULL,
            login_mode TEXT NOT NULL DEFAULT 'anggota',
            email_verified INTEGER NOT NULL DEFAULT 0,
            last_validated_at TEXT
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 3) {
          await _upgradeSessionSchema(db);
        }
      },
    );
  }

  // Build lama menyimpan token polos di kolom `token`. Pindahkan ke
  // penyimpanan aman lalu kosongkan kolomnya. Jika pemindahan gagal, sesi
  // dibersihkan beserta token aman dan pengingat; pengguna cukup login ulang.
  Future<void> _upgradeSessionSchema(Database db) async {
    final columns = (await db.rawQuery('PRAGMA table_info(sessions)'))
        .map((column) => column['name'])
        .toSet();
    if (!columns.contains('login_mode')) {
      await db.execute(
        "ALTER TABLE sessions ADD COLUMN login_mode TEXT NOT NULL DEFAULT 'anggota'",
      );
    }
    if (!columns.contains('email_verified')) {
      await db.execute(
        'ALTER TABLE sessions ADD COLUMN email_verified INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!columns.contains('last_validated_at')) {
      await db.execute(
        'ALTER TABLE sessions ADD COLUMN last_validated_at TEXT',
      );
    }

    final rows = await db.query('sessions', limit: 1);
    if (rows.isEmpty) return;

    final legacyToken = rows.first['token']?.toString() ?? '';

    if (legacyToken.isEmpty) return;

    try {
      await tokenStore.write(legacyToken);
      await db.update('sessions', {'token': ''});
    } catch (_) {
      await _clearStoredSession(db);
    }
  }

  // Menyimpan sesi login. Token masuk penyimpanan aman, sisanya ke SQLite.
  Future<void> saveSession({
    required String token,
    required int userId,
    required String nama,
    required String email,
    String? expiresAt,
    String loginMode = 'anggota',
    bool emailVerified = false,
  }) async {
    final db = await database;

    await tokenStore.write(token);

    await db.transaction((txn) async {
      await txn.delete('sessions');

      await txn.insert('sessions', {
        'token': '',
        'user_id': userId,
        'nama': nama,
        'email': email,
        'expires_at': expiresAt,
        'created_at': DateTime.now().toIso8601String(),
        'login_mode': loginMode,
        'email_verified': emailVerified ? 1 : 0,
        'last_validated_at': DateTime.now().toIso8601String(),
      });
    });
  }

  // Mengambil sesi login beserta token. Sesi tanpa token yang bisa dibaca
  // dianggap rusak dan dihapus.
  @override
  Future<Map<String, dynamic>?> getSession() async {
    final db = await database;

    final result = await db.query('sessions', limit: 1);

    if (result.isEmpty) {
      return null;
    }

    String? token;

    try {
      token = await tokenStore.read();
    } catch (_) {
      token = null;
    }

    if (token == null || token.isEmpty) {
      await clearSession();
      return null;
    }

    return {...result.first, 'token': token};
  }

  // Memperbarui data profil hasil validasi ulang ke server.
  @override
  Future<void> updateProfile({
    required String nama,
    required String email,
    required bool emailVerified,
  }) async {
    final db = await database;

    await db.update('sessions', {
      'nama': nama,
      'email': email,
      'email_verified': emailVerified ? 1 : 0,
      'last_validated_at': DateTime.now().toIso8601String(),
    });
  }

  // Mengganti token setelah pembaruan sesi di server.
  @override
  Future<void> replaceToken({required String token, String? expiresAt}) async {
    final db = await database;

    await tokenStore.write(token);
    await db.update('sessions', {'expires_at': expiresAt});
  }

  // Menghapus sesi saat logout, pencabutan, atau kedaluwarsa.
  @override
  Future<void> clearSession() async {
    final db = await database;
    await _clearStoredSession(db);
  }

  // Pakai database yang sedang dibuka saat migrasi agar tidak membuka ulang
  // koneksi melalui getter database di dalam onUpgrade.
  Future<void> _clearStoredSession(DatabaseExecutor db) async {
    await db.delete('sessions');

    try {
      await tokenStore.delete();
    } catch (_) {
      // Token sudah tidak terhubung ke sesi mana pun.
    }
    onSessionCleared?.call();
  }
}
