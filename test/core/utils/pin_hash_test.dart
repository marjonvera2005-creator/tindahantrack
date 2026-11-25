import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/pin_hash.dart';

String hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  group('PBKDF2-HMAC-SHA256 matches published test vectors', () {
    final p = utf8.encode('password');
    final s = utf8.encode('salt');

    test('1 iteration', () {
      expect(
        hex(PinHash.pbkdf2(p, s, 1)),
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b',
      );
    });

    test('2 iterations', () {
      expect(
        hex(PinHash.pbkdf2(p, s, 2)),
        'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
      );
    });

    test('4096 iterations', () {
      expect(
        hex(PinHash.pbkdf2(p, s, 4096)),
        'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a',
      );
    });
  });

  test('create and verify', () {
    final encoded = PinHash.create('4827', iterations: 50);
    expect(encoded.startsWith(r'pbkdf2-sha256$50$'), isTrue);
    expect(PinHash.verify('4827', encoded), isTrue);
    expect(PinHash.verify('4828', encoded), isFalse);
    expect(PinHash.verify('482', encoded), isFalse);
  });

  test('same PIN gives different hashes (random salt)', () {
    expect(
      PinHash.create('1234', iterations: 10),
      isNot(PinHash.create('1234', iterations: 10)),
    );
  });

  test('malformed stored values never verify', () {
    expect(PinHash.verify('1234', ''), isFalse);
    expect(PinHash.verify('1234', 'garbage'), isFalse);
    expect(PinHash.verify('1234', r'pbkdf2-sha256$x$a$b'), isFalse);
    expect(PinHash.verify('1234', r'pbkdf2-sha256$10$!!$!!'), isFalse);
  });
}
