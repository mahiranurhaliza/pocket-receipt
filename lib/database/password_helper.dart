import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

class PasswordHelper {
  static String generateSalt([int length = 16]) {
    final random = Random.secure();
    final bytes = List<int>.generate(length, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String hashPassword(String password, String salt) {
    final bytes = utf8.encode('$salt:$password');
    return sha256.convert(bytes).toString();
  }

  static bool verifyPassword({
    required String inputPassword,
    required String storedSalt,
    required String storedHash,
  }) {
    return hashPassword(inputPassword, storedSalt) == storedHash;
  }
}