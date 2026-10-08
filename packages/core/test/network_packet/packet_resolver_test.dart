import 'dart:typed_data';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/network_packet/packet_resolver.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/heartbeat_packet.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_types.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tests for [resolveNetworkPacket], the receive path shared by [UdpSocket].
void main() {
  group('resolveNetworkPacket', () {
    test('resolves every implemented packet type', () {
      final packets = <NetworkPacket>[
        const BroadcastPacket(77, 'resolver-pc'),
        const ConnectRequestPacket(11, 22),
        const ConnectAcknowledgePacket(22, true),
        const ConnectAcknowledgePacket(22, false),
        const DataPacket(5, 99, ControllerState.neutral),
        const HeartbeatPacket(100),
        const IdConflictPacket(101),
        const DisconnectPacket(102),
      ];

      for (final packet in packets) {
        final resolved = resolveNetworkPacket(packet.toBuffer());
        expect(resolved, isNotNull);
        expect(resolved.runtimeType, packet.runtimeType);
        expect(resolved!.toBuffer(), packet.toBuffer());
      }
    });

    test('returns null for empty, truncated, and unknown types', () {
      expect(resolveNetworkPacket(Uint8List(0)), isNull);
      expect(
        resolveNetworkPacket(Uint8List.fromList([packetTypeBroadcast])),
        isNull,
      );
      expect(
        resolveNetworkPacket(
          Uint8List.fromList([42, NetworkPacket.version]),
        ),
        isNull,
      );
    });

    test('returns null on version mismatch', () {
      final bad = Uint8List.fromList(
        const BroadcastPacket(1, 'pc').toBuffer(),
      )..[1] = NetworkPacket.version + 1;
      expect(resolveNetworkPacket(bad), isNull);
    });

    test('returns null for tampered payload or hash', () {
      final original = const ConnectRequestPacket(1, 2).toBuffer();

      final tamperedPayload = Uint8List.fromList(original)..[2] ^= 0xFF;
      expect(resolveNetworkPacket(tamperedPayload), isNull);

      final tamperedHash = Uint8List.fromList(original)
        ..[original.length - 1] ^= 0x01;
      expect(resolveNetworkPacket(tamperedHash), isNull);
    });

    test('returns null for hashed packets with wrong length', () {
      final short = Uint8List.fromList(
        const ConnectRequestPacket(1, 2).toBuffer().sublist(0, 10),
      );
      expect(resolveNetworkPacket(short), isNull);
    });
  });
}
