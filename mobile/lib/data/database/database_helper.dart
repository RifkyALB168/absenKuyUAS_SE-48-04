import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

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
      version: 2,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE sessions ADD COLUMN login_mode TEXT NOT NULL DEFAULT 'anggota'",
          );
        }
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            token TEXT NOT NULL,
            user_id INTEGER NOT NULL,
            nama TEXT NOT NULL,
            email TEXT NOT NULL,
            login_mode TEXT NOT NULL DEFAULT 'anggota',
            expires_at TEXT,
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
  }

  // Menyimpan sesi login.
  Future<void> saveSession({
    required String token,
    required int userId,
    required String nama,
    required String email,
    String loginMode = 'anggota',
    String? expiresAt,
  }) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete('sessions');

      await txn.insert('sessions', {
        'token': token,
        'user_id': userId,
        'nama': nama,
        'email': email,
        'login_mode': loginMode,
        'expires_at': expiresAt,
        'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  // Mengambil sesi login.
  Future<Map<String, dynamic>?> getSession() async {
    final db = await database;

    final result = await db.query('sessions', limit: 1);

    if (result.isEmpty) {
      return null;
    }

    return result.first;
  }

  // Menghapus sesi saat logout.
  Future<void> clearSession() async {
    final db = await database;
    await db.delete('sessions');
    onSessionCleared?.call();
  }
}
