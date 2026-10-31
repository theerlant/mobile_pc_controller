import 'dart:io';

import 'package:desktop_client/services/client/pending_connection.dart';
import 'package:flutter_test/flutter_test.dart';

PendingConnection _pending({bool verifySent = false}) => PendingConnection(
  requestId: 11,
  sessionToken: 22,
  mobileDeviceId: 33,
  mobileDeviceName: 'phone',
  address: InternetAddress.loopbackIPv4,
  port: 5000,
  compareCode: '123456',
  verifySent: verifySent,
);

void main() {
  group('PendingConnection', () {
    test('starts unverified', () {
      final pending = _pending();

      expect(pending.verifySent, isFalse);
      expect(pending.compareCode, '123456');
    });

    test('copyWith marks the verification sent and keeps the identity', () {
      final verified = _pending().copyWith(verifySent: true);

      expect(verified.verifySent, isTrue);
      expect(verified.requestId, 11);
      expect(verified.sessionToken, 22);
      expect(verified.mobileDeviceId, 33);
      expect(verified.mobileDeviceName, 'phone');
      expect(verified.address, InternetAddress.loopbackIPv4);
      expect(verified.port, 5000);
      expect(verified.compareCode, '123456');
    });

    test('copyWith without arguments preserves the flag', () {
      expect(_pending(verifySent: true).copyWith().verifySent, isTrue);
    });
  });
}
