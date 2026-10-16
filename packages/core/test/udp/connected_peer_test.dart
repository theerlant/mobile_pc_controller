import 'dart:io';

import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/udp/connected_peer.dart';
import 'package:flutter_test/flutter_test.dart';

ConnectedPeer _peer() => ConnectedPeer(
      deviceId: 0x12345678,
      deviceName: 'Rig',
      address: InternetAddress.loopbackIPv4,
      port: 5000,
      sessionToken: 1111,
    );

void main() {
  group('ConnectedPeer', () {
    test('stores endpoint, identity, and session token', () {
      final peer = _peer();
      expect(peer.deviceId, 0x12345678);
      expect(peer.deviceName, 'Rig');
      expect(peer.address, InternetAddress.loopbackIPv4);
      expect(peer.port, 5000);
      expect(peer.sessionToken, 1111);
      expect(peer.lastSequence, isNull);
    });

    test('fromBroadcast maps packet and sender endpoint', () {
      final peer = ConnectedPeer.fromBroadcast(
        const BroadcastPacket(77, 'feeder'),
        address: InternetAddress.loopbackIPv4,
        port: 6000,
        sessionToken: 2222,
      );
      expect(peer.deviceId, 77);
      expect(peer.deviceName, 'feeder');
      expect(peer.port, 6000);
      expect(peer.sessionToken, 2222);
    });

    test('updateEndpoint reports change and swaps address/port', () {
      final peer = _peer();

      expect(
        peer.updateEndpoint(InternetAddress.loopbackIPv4, 5000),
        isFalse,
      );

      expect(
        peer.updateEndpoint(InternetAddress('127.0.0.2'), 6000),
        isTrue,
      );
      expect(peer.address.address, '127.0.0.2');
      expect(peer.port, 6000);
    });

    test('verifySequence accepts first and newer, rejects replay/stale', () {
      final peer = _peer();

      expect(peer.verifySequence(10), isTrue);
      expect(peer.lastSequence, 10);

      expect(peer.verifySequence(11), isTrue);
      expect(peer.verifySequence(100), isTrue); // gap from loss is fine
      expect(peer.lastSequence, 100);

      expect(peer.verifySequence(100), isFalse); // replay
      expect(peer.verifySequence(50), isFalse); // stale
      expect(peer.lastSequence, 100);
    });

    test('equality is by deviceId', () {
      final a = _peer();
      final b = ConnectedPeer(
        deviceId: 0x12345678,
        deviceName: 'Other name',
        address: InternetAddress('127.0.0.2'),
        port: 9999,
        sessionToken: 9999,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);

      expect(
        a ==
            ConnectedPeer(
              deviceId: 1,
              deviceName: 'Rig',
              address: InternetAddress.loopbackIPv4,
              port: 5000,
              sessionToken: 1111,
            ),
        isFalse,
      );
    });
  });
}
