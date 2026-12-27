import 'dart:async';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/files/csv_share_cache.dart';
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

  static const int _schemaVersion = 4;

  static Database? _database;
  Map<String, dynamic>? _temporarySession;

  /// Dipanggil setiap kali sesi dihapus, mis. untuk membatalkan pengingat.
  FutureOr<void> Function()? onSessionCleared;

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
        await _createSessionTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 3) {
          await _upgradeSessionSchema(db);
        }
        if (oldVersion < 4) {
          await _replaceEmailWithUsername(db);
        }
      },
    );
  }

  Future<void> _createSessionTable(DatabaseExecutor db) => db.execute('''
    CREATE TABLE sessions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      token TEXT NOT NULL,
      user_id INTEGER NOT NULL,
      nama TEXT NOT NULL,
      username TEXT NOT NULL DEFAULT '',
      nim TEXT,
      expires_at TEXT,
      created_at TEXT NOT NULL,
      login_mode TEXT NOT NULL DEFAULT 'anggota',
      last_validated_at TEXT
    )
  ''');

  // Sesi akun lama tetap berlaku. Email lokal dibuang; username dan NIM diisi
  // dari server pada validasi sesi berikutnya.
  Future<void> _replaceEmailWithUsername(Database db) async {
    await db.execute('ALTER TABLE sessions RENAME TO sessions_v3');
    await _createSessionTable(db);
    await db.execute('''
      INSERT INTO sessions
        (id, token, user_id, nama, expires_at, created_at, login_mode,
         last_validated_at)
      SELECT id, token, user_id, nama, expires_at, created_at, login_mode,
             last_validated_at
      FROM sessions_v3
    ''');
    await db.execute('DROP TABLE sessions_v3');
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

  // Sesi tanpa "Tetap masuk" hanya berada di memori proses aplikasi.
  // Sesi persisten menyimpan metadata di SQLite dan token di penyimpanan aman.
  @override
  Future<void> saveSession({
    required String token,
    required int userId,
    required String nama,
    required String username,
    String? nim,
    String? expiresAt,
    String loginMode = 'anggota',
    bool persistent = true,
  }) async {
    final db = await database;
    _temporarySession = null;
    await _clearStoredSession(db);
    final metadata = <String, dynamic>{
      'user_id': userId,
      'nama': nama,
      'username': username,
      'nim': nim,
      'expires_at': expiresAt,
      'created_at': DateTime.now().toIso8601String(),
      'login_mode': loginMode,
      'last_validated_at': DateTime.now().toIso8601String(),
    };
    if (!persistent) {
      _temporarySession = {...metadata, 'token': token, 'is_persistent': false};
      return;
    }
    try {
      await tokenStore.write(token);
      await db.insert('sessions', {...metadata, 'token': ''});
    } catch (_) {
      await _clearStoredSession(db);
      rethrow;
    }
  }

  // Mengambil sesi login beserta token. Sesi tanpa token yang bisa dibaca
  // dianggap rusak dan dihapus.
  @override
  Future<Map<String, dynamic>?> getSession() async {
    if (_temporarySession case final session?) return {...session};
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

    return {...result.first, 'token': token, 'is_persistent': true};
  }

  // Memperbarui data profil hasil validasi ulang ke server.
  @override
  Future<void> updateProfile({
    required String nama,
    required String username,
    required String? nim,
  }) async {
    if (_temporarySession case final session?) {
      _temporarySession = {
        ...session,
        'nama': nama,
        'username': username,
        'nim': nim,
        'last_validated_at': DateTime.now().toIso8601String(),
      };
      return;
    }
    final db = await database;

    await db.update('sessions', {
      'nama': nama,
      'username': username,
      'nim': nim,
      'last_validated_at': DateTime.now().toIso8601String(),
    });
  }

  // Mengganti token setelah pembaruan sesi di server.
  @override
  Future<void> replaceToken({required String token, String? expiresAt}) async {
    if (_temporarySession case final session?) {
      _temporarySession = {...session, 'token': token, 'expires_at': expiresAt};
      return;
    }
    final db = await database;

    await tokenStore.write(token);
    await db.update('sessions', {'expires_at': expiresAt});
  }

  // Menghapus sesi saat logout, pencabutan, atau kedaluwarsa.
  @override
  Future<void> clearSession() async {
    _temporarySession = null;
    final db = await database;
    await _clearStoredSession(db);
  }

  /// Menghapus sesi yang tokennya ditolak server. Sesi baru dari login ulang
  /// tidak ikut terhapus oleh jawaban permintaan lama.
  Future<void> clearRejectedSession(String token) async {
    final session = await getSession();
    if (session?['token'] == token) await clearSession();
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
    await CsvShareCache.instance.clear();
    await onSessionCleared?.call();
  }
}
