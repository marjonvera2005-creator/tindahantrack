import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Salted, slow hash for the optional app PIN (PBKDF2-HMAC-SHA256).
///
/// The PIN is a convenience lock, not encryption: it stops someone casually
/// opening the app. The hash itself is kept in Android's encrypted storage.
abstract final class PinHash {
  static const int defaultIterations = 20000;
  static const String _scheme = 'pbkdf2-sha256';

  /// Returns "pbkdf2-sha256$iterations$salt$hash" (base64 parts).
  static String create(String pin, {int iterations = defaultIterations}) {
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final hash = pbkdf2(utf8.encode(pin), salt, iterations);
    return '$_scheme\$$iterations\$${base64.encode(salt)}\$${base64.encode(hash)}';
  }

  /// True if [pin] matches [encoded]. Malformed input returns false.
  static bool verify(String pin, String encoded) {
    final parts = encoded.split(r'$');
    if (parts.length != 4 || parts[0] != _scheme) return false;
    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations < 1) return false;
    try {
      final salt = base64.decode(parts[2]);
      final expected = base64.decode(parts[3]);
      final actual = pbkdf2(utf8.encode(pin), salt, iterations);
      return _constantTimeEquals(actual, expected);
    } on FormatException {
      return false;
    }
  }

  /// PBKDF2 with HMAC-SHA256, one 32-byte block (RFC 8018).
  static Uint8List pbkdf2(List<int> password, List<int> salt, int iterations) {
    final hmac = Hmac(sha256, password);
    final block = Uint8List.fromList([...salt, 0, 0, 0, 1]);
    var u = hmac.convert(block).bytes;
    final result = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < result.length; j++) {
        result[j] ^= u[j];
      }
    }
    return result;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
