import 'dart:async';
import 'dart:async' as dart_async;

import 'package:firebase_auth/firebase_auth.dart';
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
  AuthService({FirebaseAuth? firebaseAuth})
      : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _firebaseAuth;

  static Database? _db;
  static const _storage = FlutterSecureStorage();
  static const _sessionKey = 'logged_in_user_id';
  static const _uidSessionKey = 'logged_in_firebase_uid';
  static const _entrySourceKey = 'auth_entry_source';
  static const String defaultServerClientId =
      '997767118089-do7aggj53kd8fvfn1l0mjd5al6s7a77p.apps.googleusercontent.com';
  static bool _googleInitialized = false;

  static final ValueNotifier<SessionSnapshot> activeSessionNotifier =
      ValueNotifier<SessionSnapshot>(const SessionSnapshot());

  dart_async.Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'receipt_auth.db');

    _db = await openDatabase(
      path,
      version: 4,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            uid TEXT,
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

        if (oldVersion < 4) {
          await db.execute(
            'ALTER TABLE users ADD COLUMN uid TEXT',
          ).catchError((_) async {});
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

  Future<Map<String, Object?>?> _findUserRowByEmail(String email) async {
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
    if (user.id != null) {
      await _storage.write(key: _sessionKey, value: user.id.toString());
    } else {
      await _storage.delete(key: _sessionKey);
    }

    final cleanUid = (user.uid ?? '').trim();
    if (cleanUid.isNotEmpty) {
      await _storage.write(key: _uidSessionKey, value: cleanUid);
    } else {
      await _storage.delete(key: _uidSessionKey);
    }

    await _storage.write(key: _entrySourceKey, value: source.name);
    activeSessionNotifier.value = SessionSnapshot(
      user: user,
      entrySource: source,
    );
  }

  String _mapFirebaseAuthError(FirebaseAuthException e, {required bool isSignup}) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Silakan login atau gunakan metode yang sesuai.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'weak-password':
        return 'Password terlalu lemah (minimal 6 karakter).';
      case 'user-not-found':
      case 'invalid-credential':
        return isSignup
            ? 'Gagal mendaftarkan akun. Periksa kembali email dan password.'
            : 'Email atau password tidak sesuai.';
      case 'wrong-password':
        return 'Password salah.';
      case 'account-exists-with-different-credential':
        return 'Email ini sudah terdaftar dengan metode login berbeda.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Silakan coba lagi.';
      default:
        return e.message ?? 'Terjadi kesalahan autentikasi (${e.code}).';
    }
  }

  /// Signup email & password via Firebase Auth + cache profil lokal.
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

    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final fbUser = credential.user;
      if (fbUser == null) {
        return const AuthResult(
          success: false,
          message: 'Gagal membuat akun di Firebase.',
        );
      }

      await fbUser.updateDisplayName(cleanName);
      final createdAt = DateTime.now().toIso8601String();
      final db = await database;
      final salt = PasswordHelper.generateSalt();
      final hash = PasswordHelper.hashPassword(password, salt);

      final existingRow = await _findUserRowByEmail(cleanEmail);
      int localId;
      if (existingRow == null) {
        localId = await db.insert('users', {
          'uid': fbUser.uid,
          'name': cleanName,
          'email': cleanEmail,
          'password_hash': hash,
          'salt': salt,
          'auth_provider': 'local',
          'created_at': createdAt,
        });
      } else {
        localId = existingRow['id'] as int;
        await db.update(
          'users',
          {
            'uid': fbUser.uid,
            'name': cleanName,
            'password_hash': hash,
            'salt': salt,
            'auth_provider': 'local',
          },
          where: 'id = ?',
          whereArgs: [localId],
        );
      }

      final createdUser = UserModel(
        id: localId,
        uid: fbUser.uid,
        name: cleanName,
        email: fbUser.email?.trim().toLowerCase() ?? cleanEmail,
        authProvider: 'local',
        createdAt: createdAt,
      );

      await _persistSession(createdUser, AuthEntrySource.signup);

      return AuthResult(
        success: true,
        message: 'Akun berhasil dibuat.',
        user: createdUser,
      );
    } on FirebaseAuthException catch (e) {
      return AuthResult(
        success: false,
        message: _mapFirebaseAuthError(e, isSignup: true),
      );
    } catch (e) {
      return AuthResult(
        success: false,
        message: 'Gagal mendaftarkan akun: $e',
      );
    }
  }

  /// Login email & password via Firebase Auth + sinkronisasi cache lokal.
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

    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final fbUser = credential.user;
      if (fbUser == null) {
        return const AuthResult(
          success: false,
          message: 'Gagal masuk ke akun.',
        );
      }

      final existingRow = await _findUserRowByEmail(cleanEmail);
      final resolvedEmail = fbUser.email?.trim().toLowerCase() ?? cleanEmail;
      final resolvedName = (fbUser.displayName?.trim().isNotEmpty ?? false)
          ? fbUser.displayName!.trim()
          : ((existingRow?['name'] as String?)?.trim().isNotEmpty ?? false)
              ? (existingRow!['name'] as String).trim()
              : resolvedEmail.split('@').first;
      final createdAt = (existingRow?['created_at'] as String?) ??
          DateTime.now().toIso8601String();

      final db = await database;
      int localId;
      if (existingRow == null) {
        localId = await db.insert('users', {
          'uid': fbUser.uid,
          'name': resolvedName,
          'email': resolvedEmail,
          'password_hash': null,
          'salt': null,
          'auth_provider': 'local',
          'created_at': createdAt,
        });
      } else {
        localId = existingRow['id'] as int;
        await db.update(
          'users',
          {
            'uid': fbUser.uid,
            'name': resolvedName,
          },
          where: 'id = ?',
          whereArgs: [localId],
        );
      }

      final activeUser = UserModel(
        id: localId,
        uid: fbUser.uid,
        name: resolvedName,
        email: resolvedEmail,
        authProvider:
            ((existingRow?['auth_provider'] as String?) ?? 'local').trim(),
        createdAt: createdAt,
      );

      await _persistSession(activeUser, AuthEntrySource.login);

      return AuthResult(
        success: true,
        message: 'Login berhasil.',
        user: activeUser,
      );
    } on FirebaseAuthException catch (e) {
      return AuthResult(
        success: false,
        message: _mapFirebaseAuthError(e, isSignup: false),
      );
    } catch (e) {
      return AuthResult(
        success: false,
        message: 'Terjadi kesalahan saat login: $e',
      );
    }
  }

  /// Sign Up & Sign In with Google melalui GoogleSignIn + FirebaseAuth.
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

      final idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        return const AuthResult(
          success: false,
          message: 'Token autentikasi Google tidak ditemukan.',
        );
      }

      final oauthCredential = GoogleAuthProvider.credential(idToken: idToken);
      final userCredential =
          await _firebaseAuth.signInWithCredential(oauthCredential);
      final fbUser = userCredential.user;
      if (fbUser == null) {
        return const AuthResult(
          success: false,
          message: 'Gagal menghubungkan akun Google ke Firebase.',
        );
      }

      final cleanEmail = (fbUser.email ?? googleUser.email).trim().toLowerCase();
      if (cleanEmail.isEmpty) {
        return const AuthResult(
          success: false,
          message: 'Email dari akun Google tidak tersedia.',
        );
      }

      final rawName = (fbUser.displayName ?? googleUser.displayName)?.trim();
      final fallbackName = cleanEmail.split('@').first;
      final cleanName =
          (rawName == null || rawName.isEmpty) ? fallbackName : rawName;

      if ((fbUser.displayName ?? '').trim().isEmpty) {
        await fbUser.updateDisplayName(cleanName);
      }

      final db = await database;
      final existingRow = await _findUserRowByEmail(cleanEmail);
      final createdAt = (existingRow?['created_at'] as String?) ??
          DateTime.now().toIso8601String();

      int localId;
      if (existingRow == null) {
        localId = await db.insert('users', {
          'uid': fbUser.uid,
          'name': cleanName,
          'email': cleanEmail,
          'password_hash': null,
          'salt': null,
          'auth_provider': 'google',
          'created_at': createdAt,
        });
      } else {
        localId = existingRow['id'] as int;
        await db.update(
          'users',
          {
            'uid': fbUser.uid,
            'name': cleanName,
            'auth_provider': 'google',
          },
          where: 'id = ?',
          whereArgs: [localId],
        );
      }

      final activeUser = UserModel(
        id: localId,
        uid: fbUser.uid,
        name: cleanName,
        email: cleanEmail,
        authProvider: 'google',
        createdAt: createdAt,
      );

      await _persistSession(activeUser, resolvedSource);

      return AuthResult(
        success: true,
        message: isSignup
            ? 'Akun Google berhasil didaftarkan.'
            : 'Berhasil masuk dengan akun Google.',
        user: activeUser,
      );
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
    } on FirebaseAuthException catch (e) {
      return AuthResult(
        success: false,
        message: _mapFirebaseAuthError(e, isSignup: isSignup),
      );
    } catch (e) {
      return AuthResult(
        success: false,
        message: 'Terjadi kesalahan saat Google Sign-In: $e',
      );
    }
  }

  Future<UserModel?> getCurrentUser() async {
    final fbUser = _firebaseAuth.currentUser;
    if (fbUser != null) {
      final cleanEmail = (fbUser.email ?? '').trim().toLowerCase();
      final existingRow =
          cleanEmail.isNotEmpty ? await _findUserRowByEmail(cleanEmail) : null;
      final resolvedName = (fbUser.displayName?.trim().isNotEmpty ?? false)
          ? fbUser.displayName!.trim()
          : ((existingRow?['name'] as String?)?.trim().isNotEmpty ?? false)
              ? (existingRow!['name'] as String).trim()
              : (cleanEmail.isNotEmpty ? cleanEmail.split('@').first : 'You');

      return UserModel(
        id: existingRow?['id'] as int?,
        uid: fbUser.uid,
        name: resolvedName,
        email: cleanEmail,
        authProvider:
            ((existingRow?['auth_provider'] as String?) ?? 'google').trim(),
        createdAt: (existingRow?['created_at'] as String?) ??
            DateTime.now().toIso8601String(),
      );
    }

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
    await _storage.delete(key: _uidSessionKey);
    await _storage.delete(key: _entrySourceKey);
    activeSessionNotifier.value = const SessionSnapshot();
    try {
      await _firebaseAuth.signOut();
    } catch (_) {}
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}
  }
}