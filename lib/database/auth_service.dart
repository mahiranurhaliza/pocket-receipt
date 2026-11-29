import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'password_helper.dart';
import 'user_model.dart';

enum AuthEntrySource {
  signup,
  login,
}

class SessionSnapshot {
  final UserModel? user;
  final AuthEntrySource? entrySource;

  const SessionSnapshot({
    this.user,
    this.entrySource,
  });
}

class AuthResult {
  final bool success;
  final String message;
  final UserModel? user;

  const AuthResult({
    required this.success,
    required this.message,
    this.user,
  });
}

class AuthService {
  static Database? _db;
  static const _storage = FlutterSecureStorage();
  static const _sessionKey = 'logged_in_user_id';
  static const _entrySourceKey = 'auth_entry_source';
  static const String defaultServerClientId =
      '959333185226-3ehlgvb0dbc2j5mkk3s03qu2n5hboreq.apps.googleusercontent.com';
  static bool _googleInitialized = false;

  static final ValueNotifier<SessionSnapshot> activeSessionNotifier =
      ValueNotifier<SessionSnapshot>(const SessionSnapshot());

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'receipt_auth.db');

    _db = await openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE COLLATE NOCASE,
            password_hash TEXT,
            salt TEXT,
            auth_provider TEXT NOT NULL DEFAULT 'local',
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE UNIQUE INDEX idx_users_email_normalized ON users (LOWER(TRIM(email)))',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'UPDATE users SET email = LOWER(TRIM(email))',
          );
          await db.execute('''
            DELETE FROM users
            WHERE id NOT IN (
              SELECT MIN(id) FROM users GROUP BY LOWER(TRIM(email))
            )
          ''');
          await db.execute(
            'CREATE UNIQUE INDEX IF NOT EXISTS idx_users_email_normalized ON users (LOWER(TRIM(email)))',
          );
        }

        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE users_new (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              email TEXT NOT NULL UNIQUE COLLATE NOCASE,
              password_hash TEXT,
              salt TEXT,
              auth_provider TEXT NOT NULL DEFAULT 'local',
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            INSERT INTO users_new (id, name, email, password_hash, salt, auth_provider, created_at)
            SELECT id, name, LOWER(TRIM(email)), password_hash, salt, 'local', created_at
            FROM users
          ''');
          await db.execute('DROP TABLE users');
          await db.execute('ALTER TABLE users_new RENAME TO users');
          await db.execute(
            'CREATE UNIQUE INDEX IF NOT EXISTS idx_users_email_normalized ON users (LOWER(TRIM(email)))',
          );
        }
      },
    );
    return _db!;
  }

  Future<void> _ensureGoogleInitialized({
    String? clientId,
    String serverClientId = defaultServerClientId,
  }) async {
    if (_googleInitialized) return;
    final resolvedServerClientId = serverClientId.trim().isEmpty
        ? defaultServerClientId
        : serverClientId.trim();
    await GoogleSignIn.instance.initialize(
      clientId: clientId,
      serverClientId: resolvedServerClientId,
    );
    _googleInitialized = true;
  }

  Future<Map<String, dynamic>?> _findUserRowByEmail(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return null;

    final db = await database;
    final rows = await db.query(
      'users',
      where: 'LOWER(TRIM(email)) = ?',
      whereArgs: [cleanEmail],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first;
  }

  Future<bool> isEmailRegistered(String email) async {
    final row = await _findUserRowByEmail(email);
    return row != null;
  }

  Future<void> _persistSession(UserModel user, AuthEntrySource source) async {
    await _storage.write(key: _sessionKey, value: user.id.toString());
    await _storage.write(key: _entrySourceKey, value: source.name);
    activeSessionNotifier.value = SessionSnapshot(
      user: user,
      entrySource: source,
    );
  }

  /// Signup manual (email & password):
  /// Selalu cek ke database apakah email sudah terdaftar (baik local maupun google).
  Future<AuthResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();

    if (cleanName.isEmpty || cleanEmail.isEmpty || password.length < 6) {
      return const AuthResult(
        success: false,
        message: 'Nama, email wajib diisi, dan password minimal 6 karakter.',
      );
    }

    final existingRow = await _findUserRowByEmail(cleanEmail);
    if (existingRow != null) {
      final provider = ((existingRow['auth_provider'] as String?) ?? 'local')
          .trim()
          .toLowerCase();
      if (provider == 'google') {
        return const AuthResult(
          success: false,
          message:
              'Email ini sudah terdaftar melalui Google. Silakan login menggunakan Google.',
        );
      }
      return const AuthResult(
        success: false,
        message:
            'Email ini sudah terdaftar melalui email & password. Silakan login menggunakan email & password.',
      );
    }

    final db = await database;
    final salt = PasswordHelper.generateSalt();
    final hash = PasswordHelper.hashPassword(password, salt);
    final createdAt = DateTime.now().toIso8601String();

    try {
      final id = await db.insert('users', {
        'name': cleanName,
        'email': cleanEmail,
        'password_hash': hash,
        'salt': salt,
        'auth_provider': 'local',
        'created_at': createdAt,
      });

      final createdUser = UserModel(
        id: id,
        name: cleanName,
        email: cleanEmail,
        authProvider: 'local',
        createdAt: createdAt,
      );

      await _persistSession(createdUser, AuthEntrySource.signup);

      return AuthResult(
        success: true,
        message: 'Akun berhasil dibuat.',
        user: createdUser,
      );
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        return const AuthResult(
          success: false,
          message:
              'Email sudah terdaftar. Silakan gunakan email lain atau login sesuai metode pendaftaran.',
        );
      }
      return AuthResult(
        success: false,
        message: 'Gagal menyimpan akun: ${e.toString()}',
      );
    }
  }

  /// Login manual (email & password):
  /// Hanya berhasil jika email terdaftar dengan metode 'local' dan password cocok.
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || password.isEmpty) {
      return const AuthResult(
        success: false,
        message: 'Email dan password wajib diisi.',
      );
    }

    final row = await _findUserRowByEmail(cleanEmail);
    if (row == null) {
      return const AuthResult(
        success: false,
        message: 'Email belum terdaftar. Silakan daftar akun terlebih dahulu.',
      );
    }

    final provider =
        ((row['auth_provider'] as String?) ?? 'local').trim().toLowerCase();
    if (provider == 'google') {
      return const AuthResult(
        success: false,
        message:
            'Akun ini terdaftar melalui Google. Silakan login menggunakan tombol Google.',
      );
    }

    final storedSalt = row['salt'] as String?;
    final storedHash = row['password_hash'] as String?;
    if (storedSalt == null || storedHash == null) {
      return const AuthResult(
        success: false,
        message:
            'Akun ini tidak memiliki kredensial email & password. Silakan gunakan metode pendaftaran yang sesuai.',
      );
    }

    final isValid = PasswordHelper.verifyPassword(
      inputPassword: password,
      storedSalt: storedSalt,
      storedHash: storedHash,
    );

    if (!isValid) {
      return const AuthResult(
        success: false,
        message: 'Password salah.',
      );
    }

    final user = UserModel.fromMap(row);
    await _persistSession(user, AuthEntrySource.login);

    return AuthResult(
      success: true,
      message: 'Login berhasil.',
      user: user,
    );
  }

  /// Autentikasi Google dengan pemisahan ketat antara signup dan login:
  /// - Jika [isSignup == true]: cek database dulu; jika email sudah ada (baik local maupun google), ditolak.
  /// - Jika [isSignup == false]: cek database dulu; jika belum terdaftar ditolak, dan jika terdaftar sebagai 'local' ditolak.
  Future<AuthResult> signInWithGoogle({
    required bool isSignup,
    AuthEntrySource? entrySource,
    String? clientId,
    String serverClientId = defaultServerClientId,
  }) async {
    final resolvedSource =
        entrySource ?? (isSignup ? AuthEntrySource.signup : AuthEntrySource.login);

    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      return const AuthResult(
        success: false,
        message: 'Google Sign-In tidak didukung di platform ini.',
      );
    }

    try {
      await _ensureGoogleInitialized(
        clientId: clientId,
        serverClientId: serverClientId,
      );

      final GoogleSignInAccount googleUser =
          await GoogleSignIn.instance.authenticate();

      final cleanEmail = googleUser.email.trim().toLowerCase();
      if (cleanEmail.isEmpty) {
        return const AuthResult(
          success: false,
          message: 'Email dari akun Google tidak tersedia.',
        );
      }

      final rawName = googleUser.displayName?.trim();
      final fallbackName = cleanEmail.split('@').first;
      final cleanName =
          (rawName == null || rawName.isEmpty) ? fallbackName : rawName;

      final db = await database;
      final existingRow = await _findUserRowByEmail(cleanEmail);

      if (isSignup) {
        if (existingRow != null) {
          final existingProvider =
              ((existingRow['auth_provider'] as String?) ?? 'local')
                  .trim()
                  .toLowerCase();
          try {
            await GoogleSignIn.instance.signOut();
          } catch (_) {}

          if (existingProvider == 'google') {
            return const AuthResult(
              success: false,
              message:
                  'Email Google ini sudah terdaftar. Silakan login menggunakan Google.',
            );
          }
          return const AuthResult(
            success: false,
            message:
                'Email ini sudah terdaftar melalui email & password. Silakan login menggunakan email & password.',
          );
        }

        final createdAt = DateTime.now().toIso8601String();
        final id = await db.insert('users', {
          'name': cleanName,
          'email': cleanEmail,
          'password_hash': null,
          'salt': null,
          'auth_provider': 'google',
          'created_at': createdAt,
        });

        final createdUser = UserModel(
          id: id,
          name: cleanName,
          email: cleanEmail,
          authProvider: 'google',
          createdAt: createdAt,
        );

        await _persistSession(createdUser, resolvedSource);

        return AuthResult(
          success: true,
          message: 'Akun Google berhasil didaftarkan.',
          user: createdUser,
        );
      } else {
        if (existingRow == null) {
          try {
            await GoogleSignIn.instance.signOut();
          } catch (_) {}
          return const AuthResult(
            success: false,
            message:
                'Akun Google ini belum terdaftar. Silakan daftar terlebih dahulu.',
          );
        }

        final existingProvider =
            ((existingRow['auth_provider'] as String?) ?? 'local')
                .trim()
                .toLowerCase();
        if (existingProvider != 'google') {
          try {
            await GoogleSignIn.instance.signOut();
          } catch (_) {}
          return const AuthResult(
            success: false,
            message:
                'Email ini terdaftar menggunakan email & password. Silakan login dengan email & password.',
          );
        }

        final existingId = existingRow['id'] as int;
        await db.update(
          'users',
          {
            'name': cleanName,
          },
          where: 'id = ?',
          whereArgs: [existingId],
        );

        final updatedRows = await db.query(
          'users',
          where: 'id = ?',
          whereArgs: [existingId],
          limit: 1,
        );
        final activeUser = UserModel.fromMap(updatedRows.first);

        await _persistSession(activeUser, resolvedSource);

        return AuthResult(
          success: true,
          message: 'Berhasil masuk dengan akun Google.',
          user: activeUser,
        );
      }
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return const AuthResult(
          success: false,
          message: 'Proses Google dibatalkan.',
        );
      }
      return AuthResult(
        success: false,
        message: 'Gagal autentikasi Google: ${e.description ?? e.code.name}',
      );
    } catch (e) {
      return AuthResult(
        success: false,
        message: 'Terjadi kesalahan saat Google Sign-In: $e',
      );
    }
  }

  Future<UserModel?> getCurrentUser() async {
    final rawId = await _storage.read(key: _sessionKey);
    if (rawId == null) return null;

    final userId = int.tryParse(rawId);
    if (userId == null) return null;

    final db = await database;
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );

    if (rows.isEmpty) {
      await _storage.delete(key: _sessionKey);
      return null;
    }
    return UserModel.fromMap(rows.first);
  }

  Future<AuthEntrySource?> getEntrySource() async {
    final raw = await _storage.read(key: _entrySourceKey);
    if (raw == AuthEntrySource.signup.name) return AuthEntrySource.signup;
    if (raw == AuthEntrySource.login.name) return AuthEntrySource.login;
    return null;
  }

  Future<SessionSnapshot> loadSessionSnapshot() async {
    final user = await getCurrentUser();
    if (user == null) {
      activeSessionNotifier.value = const SessionSnapshot();
      return const SessionSnapshot(user: null, entrySource: null);
    }
    final source = await getEntrySource();
    final snapshot = SessionSnapshot(user: user, entrySource: source);
    activeSessionNotifier.value = snapshot;
    return snapshot;
  }

  Future<void> logout() async {
    await _storage.delete(key: _sessionKey);
    await _storage.delete(key: _entrySourceKey);
    activeSessionNotifier.value = const SessionSnapshot();
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}
  }
}