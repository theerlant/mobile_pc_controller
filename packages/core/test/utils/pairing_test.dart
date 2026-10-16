import 'dart:typed_data';

import 'package:core/utils/pairing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('generatePairingCode', () {
    test('produces 6-digit codes', () {
      for (var i = 0; i < 200; i++) {
        expect(generatePairingCode(), matches(RegExp(r'^\d{6}$')));
      }
    });

    test('produces distinct codes across draws', () {
      final codes = {
        for (var i = 0; i < 200; i++) generatePairingCode(),
      };
      // 200 draws from 10^6 must not meaningfully collide.
      expect(codes.length, greaterThan(190));
    });
  });

  group('generateToken32', () {
    test('stays in unsigned 32-bit range and varies', () {
      final tokens = {for (var i = 0; i < 200; i++) generateToken32()};
      for (final token in tokens) {
        expect(token, inInclusiveRange(0, 0xFFFFFFFF));
      }
      expect(tokens.length, greaterThan(190));
    });
  });

  group('pairingCodeHash', () {
    test('is deterministic and 32 bytes', () {
      final a = pairingCodeHash('123456', 42);
      final b = pairingCodeHash('123456', 42);
      expect(a, isA<Uint8List>());
      expect(a.length, 32);
      expect(a, b);
    });

    test('binds both the code and the request id', () {
      final base = pairingCodeHash('123456', 42);
      expect(pairingCodeHash('123457', 42), isNot(base));
      expect(pairingCodeHash('123456', 43), isNot(base));
    });

    test('trims surrounding whitespace like the submit path', () {
      expect(
        pairingCodeHash('  123456\n', 42),
        pairingCodeHash('123456', 42),
      );
    });
  });

  group('isValidPairingCodeFormat', () {
    test('accepts exactly six digits', () {
      expect(isValidPairingCodeFormat('123456'), isTrue);
      expect(isValidPairingCodeFormat('000000'), isTrue);
      expect(isValidPairingCodeFormat('  123456  '), isTrue);
    });

    test('rejects malformed input', () {
      for (final bad in ['', '12345', '1234567', '12345a', '12 3456']) {
        expect(isValidPairingCodeFormat(bad), isFalse, reason: bad);
      }
    });
  });
}
