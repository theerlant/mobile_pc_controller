import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/services/server/discovered_peer.dart';
import 'package:mobile_client/services/server/peer_directory.dart';

DiscoveredPeer _peer(int id, {DateTime? lastSeen}) => DiscoveredPeer(
  deviceId: id,
  deviceName: 'PC $id',
  address: InternetAddress.loopbackIPv4,
  port: 5000 + id,
  lastSeen: lastSeen ?? DateTime(2026),
);

void main() {
  group('PeerDirectory', () {
    test('reports a peer as new only the first time', () {
      final directory = PeerDirectory();

      expect(directory.upsert(_peer(1)), isTrue);
      expect(
        directory.upsert(_peer(1, lastSeen: DateTime(2026, 1, 2))),
        isFalse,
      );

      expect(directory.snapshot, hasLength(1));
      expect(directory[1]!.lastSeen, DateTime(2026, 1, 2));
    });

    test('looks peers up by id and endpoint', () {
      final directory = PeerDirectory()..upsert(_peer(7));

      expect(directory[7]?.deviceName, 'PC 7');
      expect(directory[8], isNull);
      expect(directory.contains(7), isTrue);
      expect(directory.contains(8), isFalse);
      expect(
        directory.byEndpoint(InternetAddress.loopbackIPv4, 5007)?.deviceId,
        7,
      );
      expect(directory.byEndpoint(InternetAddress.loopbackIPv4, 9999), isNull);
    });

    test('orders the snapshot newest first', () {
      final directory = PeerDirectory()
        ..upsert(_peer(1, lastSeen: DateTime(2026, 1, 1)))
        ..upsert(_peer(2, lastSeen: DateTime(2026, 1, 3)))
        ..upsert(_peer(3, lastSeen: DateTime(2026, 1, 2)));

      expect(directory.snapshot.map((peer) => peer.deviceId), [2, 3, 1]);
    });

    test('removes only peers past the timeout', () {
      final now = DateTime(2026, 1, 1, 12);
      final directory = PeerDirectory()
        ..upsert(_peer(1, lastSeen: now.subtract(const Duration(seconds: 10))))
        ..upsert(_peer(2, lastSeen: now.subtract(const Duration(seconds: 1))));

      final removed = directory.removeStale(now, const Duration(seconds: 6));

      expect(removed, [1]);
      expect(directory.snapshot.map((peer) => peer.deviceId), [2]);
    });

    test('keeps the connected peer even when its broadcasts stop', () {
      final now = DateTime(2026, 1, 1, 12);
      final directory = PeerDirectory()
        ..upsert(_peer(1, lastSeen: now.subtract(const Duration(seconds: 30))))
        ..upsert(_peer(2, lastSeen: now.subtract(const Duration(seconds: 30))));

      final removed = directory.removeStale(
        now,
        const Duration(seconds: 6),
        keepDeviceId: 1,
      );

      expect(removed, [2]);
      expect(directory.contains(1), isTrue);
    });

    test('keeps peers whose clock runs ahead of ours', () {
      final now = DateTime(2026, 1, 1, 12);
      final directory = PeerDirectory()
        ..upsert(_peer(1, lastSeen: now.add(const Duration(seconds: 5))));

      expect(directory.removeStale(now, const Duration(seconds: 6)), isEmpty);
      expect(directory.contains(1), isTrue);
    });

    test('clear drops every peer', () {
      final directory = PeerDirectory()
        ..upsert(_peer(1))
        ..upsert(_peer(2));

      directory.clear();

      expect(directory.snapshot, isEmpty);
    });
  });
}
