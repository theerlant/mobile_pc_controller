import 'dart:typed_data';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/network_packet/packet_resolver.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/config_packets.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/heartbeat_packet.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/network_packet/packets/ping_packets.dart';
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
        const ConnectRequestPacket(11, 22, 33, 'phone', 44),
        const ConnectAcknowledgePacket.deny(22),
        ConnectAcknowledgePacket.verify(
          requestId: 22,
          codeHash: Uint8List.fromList(List.generate(32, (i) => i)),
        ),
        const ConnectFinalPacket(22, true),
        const ConnectFinalPacket(22, false),
        const DataPacket(5, 99, ControllerState.neutral),
        const HeartbeatPacket(100),
        const PingPacket(100, 3, 555),
        const PongPacket(100, 3, 555, 655),
        ConfigPacket(100, 3, 120),
        ConfigAckPacket(3, 120, true),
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
      final original = const ConnectRequestPacket(
        1,
        2,
        3,
        'phone',
        4,
      ).toBuffer();

      final tamperedPayload = Uint8List.fromList(original)..[2] ^= 0xFF;
      expect(resolveNetworkPacket(tamperedPayload), isNull);

      final tamperedHash = Uint8List.fromList(original)
        ..[original.length - 1] ^= 0x01;
      expect(resolveNetworkPacket(tamperedHash), isNull);
    });

    test('returns null for hashed packets with wrong length', () {
      final short = Uint8List.fromList(
        const ConnectRequestPacket(
          1,
          2,
          3,
          'phone',
          4,
        ).toBuffer().sublist(0, 10),
      );
      expect(resolveNetworkPacket(short), isNull);
    });

    test('accepts variable-length requests and both acknowledge forms', () {
      final noName = ConnectRequestPacket(1, 2, 3, '', 4).toBuffer();
      expect(resolveNetworkPacket(noName), isA<ConnectRequestPacket>());

      final longName = ConnectRequestPacket(
        1,
        2,
        3,
        'p' * maxDeviceNameLength,
        4,
      ).toBuffer();
      final resolvedLong = resolveNetworkPacket(longName);
      expect(resolvedLong, isA<ConnectRequestPacket>());
      expect(
        (resolvedLong as ConnectRequestPacket).requesterName,
        'p' * maxDeviceNameLength,
      );

      // Deny-length bytes carrying accept status are rejected.
      final fakeDeny = Uint8List.fromList(
        ConnectAcknowledgePacket.deny(9).toBuffer(),
      )..[2 + 4] = 1;
      expect(resolveNetworkPacket(fakeDeny), isNull);
    });

    test('resolves Plan-C requests and rejects tampered compare trailers', () {
      const requestId = 11;
      const sessionToken = 44;
      final planC = ConnectRequestPacket(
        1,
        requestId,
        33,
        'phone',
        sessionToken,
        encCode: ConnectRequestPacket.obscureCode(
          '123456',
          requestId,
          sessionToken,
        ),
      ).toBuffer();
      final resolved = resolveNetworkPacket(planC);
      expect(resolved, isA<ConnectRequestPacket>());
      expect((resolved as ConnectRequestPacket).compareCode, '123456');

      final tampered = Uint8List.fromList(planC)..[2 + 16] ^= 0xFF;
      expect(resolveNetworkPacket(tampered), isNull);
    });
  });
}
