import 'dart:io';
import 'dart:typed_data';

import 'package:core/udp/connected_peer.dart';
import 'package:core/utils/pairing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/services/server/pairing_session.dart';

const _code = '123456';
const _requestId = 42;

PairingSession _session({int maxVerifyAttempts = 3}) {
  return PairingSession(
    peer: ConnectedPeer(
      deviceId: 9,
      deviceName: 'Desktop',
      address: InternetAddress.loopbackIPv4,
      port: 5000,
      sessionToken: 1,
    ),
    code: _code,
    requestId: _requestId,
    maxVerifyAttempts: maxVerifyAttempts,
  );
}

Uint8List _proof(String code, int requestId) =>
    pairingCodeHash(code, requestId);

void main() {
  group('PairingSession', () {
    test('accepts the matching proof', () {
      final session = _session();

      expect(session.verify(_proof(_code, _requestId)), isTrue);
      expect(session.attempts, 1);
      expect(session.isExhausted, isFalse);
    });

    test('a wrong proof costs an attempt and allows a retry', () {
      final session = _session(maxVerifyAttempts: 2);

      expect(session.verify(_proof('000000', _requestId)), isNull);
      expect(session.attempts, 1);
      expect(session.isExhausted, isFalse);
    });

    test('fails once the attempt budget is spent', () {
      final session = _session(maxVerifyAttempts: 2);

      expect(session.verify(_proof('000000', _requestId)), isNull);
      expect(session.verify(_proof('000001', _requestId)), isFalse);
      expect(session.attempts, 2);
      expect(session.isExhausted, isTrue);
    });

    test('accepts a valid code after a wrong one', () {
      final session = _session(maxVerifyAttempts: 3);

      expect(session.verify(_proof('999999', _requestId)), isNull);
      expect(session.verify(_proof(_code, _requestId)), isTrue);
      expect(session.attempts, 2);
    });

    test('a proof for another request does not match', () {
      final session = _session(maxVerifyAttempts: 1);

      expect(session.verify(_proof(_code, _requestId + 1)), isFalse);
    });

    test('rejects a non-positive attempt budget', () {
      expect(() => _session(maxVerifyAttempts: 0), throwsArgumentError);
    });
  });
}
