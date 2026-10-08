import 'dart:typed_data';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/src/generic_state.dart';
import 'package:core/controller_state/src/xinput_state.dart';
import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/heartbeat_packet.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_types.dart';
import 'package:flutter_test/flutter_test.dart';

/// Round-trip / layout tests for every implemented [NetworkPacket] type.
///
/// Wire format: 2-byte header `[packetType, version]` + payload.
/// Hashed packets additionally append a 32-byte sha256 (covered in
/// `hashing_test.dart`).
///
/// `fromBytes` takes the payload slice only (header stripped), passed as a
/// view to also cover offset buffers.
Uint8List _payloadOf(Uint8List entireBuffer) =>
    Uint8List.sublistView(entireBuffer, 2);

class _FakeRouter implements PacketRouter {
  String? lastCall;
  Object? lastPacket;

  @override
  void onBroadcast(BroadcastPacket packet) {
    lastCall = 'broadcast';
    lastPacket = packet;
  }

  @override
  void onConnectRequest(ConnectRequestPacket packet) {
    lastCall = 'connectRequest';
    lastPacket = packet;
  }

  @override
  void onConnectAcknowledge(ConnectAcknowledgePacket packet) {
    lastCall = 'connectAcknowledge';
    lastPacket = packet;
  }

  @override
  void onData(DataPacket packet) {
    lastCall = 'data';
    lastPacket = packet;
  }

  @override
  void onHeartbeat(HeartbeatPacket packet) {
    lastCall = 'heartbeat';
    lastPacket = packet;
  }

  @override
  void onIdConflict(IdConflictPacket packet) {
    lastCall = 'idConflict';
    lastPacket = packet;
  }

  @override
  void onDisconnectRequest(DisconnectPacket packet) {
    lastCall = 'disconnect';
    lastPacket = packet;
  }
}

void main() {
  group('packet type ids', () {
    test('ids are distinct and match the protocol', () {
      expect(packetTypeNil, 0);
      expect(packetTypeBroadcast, 1);
      expect(packetTypeConnReq, 2);
      expect(packetTypeConnAck, 3);
      expect(packetTypeData, 4);
      expect(packetTypeHeartbeat, 5);
      expect(packetTypeIdConflict, 6);
      expect(packetTypeDisconnect, 255);
    });
  });

  group('header', () {
    test('every packet starts with [packetType, version]', () {
      final packets = <NetworkPacket>[
        const BroadcastPacket(1, 'a'),
        const ConnectRequestPacket(1, 2),
        const ConnectAcknowledgePacket(2, true),
        const DataPacket(0, 3, ControllerState.neutral),
        const HeartbeatPacket(4),
        const IdConflictPacket(5),
        const DisconnectPacket(6),
      ];
      final expectedTypes = [
        packetTypeBroadcast,
        packetTypeConnReq,
        packetTypeConnAck,
        packetTypeData,
        packetTypeHeartbeat,
        packetTypeIdConflict,
        packetTypeDisconnect,
      ];
      for (var i = 0; i < packets.length; i++) {
        final buffer = packets[i].toBuffer();
        expect(buffer[0], expectedTypes[i]);
        expect(buffer[1], NetworkPacket.version);
      }
    });
  });

  group('BroadcastPacket', () {
    test('payload layout is [deviceId le32][nameLen u8][name utf8]', () {
      const packet = BroadcastPacket(0x12345678, 'Gaming PC');
      final payload = packet.toBufferPayload();

      final view = ByteData.sublistView(payload);
      expect(view.getUint32(0, Endian.little), 0x12345678);
      expect(view.getUint8(4), 'Gaming PC'.length);
      expect(payload.sublist(5), 'Gaming PC'.codeUnits);
    });

    test('round-trip preserves deviceId and deviceName', () {
      const packet = BroadcastPacket(0x0BADF00D, 'Rig-Alpha 3000');
      final payload = _payloadOf(packet.toBuffer());

      final parsed = BroadcastPacket.fromBytes(payload);
      expect(parsed.deviceId, 0x0BADF00D);
      expect(parsed.deviceName, 'Rig-Alpha 3000');
      expect(parsed.packetType, packetTypeBroadcast);
    });

    test('empty device name round-trips', () {
      const packet = BroadcastPacket(42, '');
      final parsed = BroadcastPacket.fromBytes(_payloadOf(packet.toBuffer()));
      expect(parsed.deviceId, 42);
      expect(parsed.deviceName, '');
    });

    test('deviceName longer than 124 bytes is truncated', () {
      final longName = 'n' * 200;
      const packet = BroadcastPacket(7, '');
      final truncated = BroadcastPacket(7, longName);
      expect(
        truncated.toBufferPayload().length,
        packet.toBufferPayload().length + maxDeviceNameLength,
      );

      final parsed = BroadcastPacket.fromBytes(
        _payloadOf(truncated.toBuffer()),
      );
      expect(parsed.deviceName.length, maxDeviceNameLength);
    });

    test('short buffer throws RangeError', () {
      expect(
        () => BroadcastPacket.fromBytes(Uint8List(0)),
        throwsRangeError,
      );
      expect(
        () => BroadcastPacket.fromBytes(Uint8List.fromList([1, 2, 3])),
        throwsRangeError,
      );
    });
  });

  group('ConnectRequestPacket', () {
    test('payload layout is [targetId le32][confCode le32]', () {
      const packet = ConnectRequestPacket(0x11111111, 0x22222222);
      final buffer = packet.toBuffer();

      // 2 header + 8 payload + 32 hash.
      expect(buffer.length, 2 + 8 + 32);
      final view = ByteData.sublistView(buffer, 2, 2 + 8);
      expect(view.getUint32(0, Endian.little), 0x11111111);
      expect(view.getUint32(4, Endian.little), 0x22222222);
    });

    test('round-trip preserves targetId and confCode', () {
      const packet = ConnectRequestPacket(12345678, 87654321);
      final buffer = packet.toBuffer();
      final payload = Uint8List.sublistView(buffer, 2, 2 + 8);

      final parsed = ConnectRequestPacket.fromBytes(payload);
      expect(parsed.targetId, 12345678);
      expect(parsed.confCode, 87654321);
      expect(parsed.packetType, packetTypeConnReq);
    });

    test('payload with wrong length throws RangeError', () {
      expect(
        () => ConnectRequestPacket.fromBytes(Uint8List(0)),
        throwsRangeError,
      );
      expect(
        () => ConnectRequestPacket.fromBytes(Uint8List(7)),
        throwsRangeError,
      );
      expect(
        () => ConnectRequestPacket.fromBytes(Uint8List(9)),
        throwsRangeError,
      );
    });
  });

  group('ConnectAcknowledgePacket', () {
    test('payload layout is [confCode le32][status u8]', () {
      const accept = ConnectAcknowledgePacket(0x13579BDF, true);
      const deny = ConnectAcknowledgePacket(0x13579BDF, false);

      final acceptView =
          ByteData.sublistView(accept.toBuffer(), 2, 2 + 5);
      expect(acceptView.getUint32(0, Endian.little), 0x13579BDF);
      expect(acceptView.getUint8(4), 1);

      final denyView = ByteData.sublistView(deny.toBuffer(), 2, 2 + 5);
      expect(denyView.getUint8(4), 0);

      expect(accept.toBuffer().length, 2 + 5 + 32);
    });

    test('round-trip preserves confCode and status', () {
      for (final status in [true, false]) {
        final packet = ConnectAcknowledgePacket(99990000, status);
        final buffer = packet.toBuffer();
        final payload = Uint8List.sublistView(buffer, 2, 2 + 5);

        final parsed = ConnectAcknowledgePacket.fromBytes(payload);
        expect(parsed.confCode, 99990000);
        expect(parsed.status, status);
        expect(parsed.packetType, packetTypeConnAck);
      }
    });

    test('payload with wrong length throws RangeError', () {
      expect(
        () => ConnectAcknowledgePacket.fromBytes(Uint8List(0)),
        throwsRangeError,
      );
      expect(
        () => ConnectAcknowledgePacket.fromBytes(Uint8List(8)),
        throwsRangeError,
      );
    });
  });

  group('DataPacket', () {
    ControllerState customState() => ControllerState(
          genericState: const GenericInputState(
            x: 0.5, y: -0.25, z: 0, rx: 0, ry: 0, rz: 1,
            buttons: 3, dpad: 0,
          ),
          xinputState: const XInputState(
            leftThumbX: 0.1, leftThumbY: 0.2,
            rightThumbX: 0.3, rightThumbY: 0.4,
            leftTrigger: 0.9, rightTrigger: 0.0, buttons: 0x400,
          ),
        );

    test('payload layout is [sequence le64][confCode le32][state bytes]',
        () {
      final state = customState();
      final packet = DataPacket(42, 0x0BADF00D, state);

      final buffer = packet.toBuffer();
      expect(buffer.length, 2 + 8 + 4 + state.toBytes().length + 32);

      final view = ByteData.sublistView(buffer, 2, 2 + 8 + 4);
      expect(view.getUint64(0, Endian.little), 42);
      expect(view.getUint32(8, Endian.little), 0x0BADF00D);
      expect(
        buffer.sublist(2 + 8 + 4, buffer.length - 32),
        state.toBytes(),
      );
    });

    test('sequence is preserved on the wire for edge values', () {
      for (final seq in [0, 1, 0xFFFFFFFFFFFFFFFF]) {
        final packet = DataPacket(seq, 7, ControllerState.neutral);
        final view = ByteData.sublistView(packet.toBuffer(), 2, 2 + 8);
        expect(view.getUint64(0, Endian.little), seq);
      }
    });

    test('round-trip preserves sequence, confCode, and controller state', () {
      final state = customState();
      final packet = DataPacket(0x0102030405060708, 0x0BADF00D, state);
      final buffer = packet.toBuffer();
      final parsed = DataPacket.fromBytes(
        Uint8List.sublistView(buffer, 2, buffer.length - 32),
      );

      expect(parsed.sequence, 0x0102030405060708);
      expect(parsed.confCode, 0x0BADF00D);
      expect(parsed.stateData.toBytes(), state.toBytes());
      expect(parsed.packetType, packetTypeData);
    });

    test('payload with wrong length throws RangeError', () {
      const validLength = 8 + 4 + ControllerState.bytesLength;
      expect(() => DataPacket.fromBytes(Uint8List(0)), throwsRangeError);
      expect(
        () => DataPacket.fromBytes(Uint8List(validLength - 1)),
        throwsRangeError,
      );
      expect(
        () => DataPacket.fromBytes(Uint8List(validLength + 1)),
        throwsRangeError,
      );
    });
  });

  group('HeartbeatPacket', () {
    test('payload layout is [confCode le32]', () {
      const packet = HeartbeatPacket(0x13579BDF);
      final buffer = packet.toBuffer();
      expect(buffer.length, 2 + 4 + 32);

      final view = ByteData.sublistView(buffer, 2, 2 + 4);
      expect(view.getUint32(0, Endian.little), 0x13579BDF);
    });

    test('round-trip preserves confCode', () {
      const packet = HeartbeatPacket(42424242);
      final buffer = packet.toBuffer();
      final parsed = HeartbeatPacket.fromBytes(
        Uint8List.sublistView(buffer, 2, buffer.length - 32),
      );
      expect(parsed.confCode, 42424242);
      expect(parsed.packetType, packetTypeHeartbeat);
    });

    test('payload with wrong length throws RangeError', () {
      expect(() => HeartbeatPacket.fromBytes(Uint8List(0)), throwsRangeError);
      expect(() => HeartbeatPacket.fromBytes(Uint8List(3)), throwsRangeError);
      expect(() => HeartbeatPacket.fromBytes(Uint8List(5)), throwsRangeError);
    });
  });

  group('IdConflictPacket', () {
    test('payload layout is [deviceId le32]', () {
      const packet = IdConflictPacket(0x12345678);
      final buffer = packet.toBuffer();
      expect(buffer.length, 2 + 4 + 32);

      final view = ByteData.sublistView(buffer, 2, 2 + 4);
      expect(view.getUint32(0, Endian.little), 0x12345678);
    });

    test('round-trip preserves deviceId', () {
      const packet = IdConflictPacket(0x0BADF00D);
      final buffer = packet.toBuffer();
      final parsed = IdConflictPacket.fromBytes(
        Uint8List.sublistView(buffer, 2, buffer.length - 32),
      );
      expect(parsed.deviceId, 0x0BADF00D);
      expect(parsed.packetType, packetTypeIdConflict);
    });

    test('payload with wrong length throws RangeError', () {
      expect(() => IdConflictPacket.fromBytes(Uint8List(0)), throwsRangeError);
      expect(() => IdConflictPacket.fromBytes(Uint8List(3)), throwsRangeError);
      expect(() => IdConflictPacket.fromBytes(Uint8List(5)), throwsRangeError);
    });
  });

  group('DisconnectPacket', () {
    test('payload layout is [confCode le32]', () {
      const packet = DisconnectPacket(0x13579BDF);
      final buffer = packet.toBuffer();
      expect(buffer.length, 2 + 4 + 32);

      final view = ByteData.sublistView(buffer, 2, 2 + 4);
      expect(view.getUint32(0, Endian.little), 0x13579BDF);
    });

    test('round-trip preserves confCode', () {
      const packet = DisconnectPacket(77770000);
      final buffer = packet.toBuffer();
      final parsed = DisconnectPacket.fromBytes(
        Uint8List.sublistView(buffer, 2, buffer.length - 32),
      );
      expect(parsed.confCode, 77770000);
      expect(parsed.packetType, packetTypeDisconnect);
    });

    test('payload with wrong length throws RangeError', () {
      expect(() => DisconnectPacket.fromBytes(Uint8List(0)), throwsRangeError);
      expect(() => DisconnectPacket.fromBytes(Uint8List(3)), throwsRangeError);
      expect(() => DisconnectPacket.fromBytes(Uint8List(5)), throwsRangeError);
    });
  });

  group('ControllerState bytes', () {
    test('bytesLength matches the sum of both states', () {
      expect(
        ControllerState.bytesLength,
        GenericInputState.bytesLength + XInputState.bytesLength,
      );
      expect(ControllerState.neutral.toBytes().lengthInBytes,
          ControllerState.bytesLength);
    });

    test('round-trip preserves generic and xinput state', () {
      final state = ControllerState(
        genericState: const GenericInputState(
          x: 0.75, y: -0.5, z: 0.125, rx: 1, ry: -1, rz: 0,
          buttons: 0xA5A5A5A5, dpad: 4500,
        ),
        xinputState: const XInputState(
          leftThumbX: -1, leftThumbY: 1,
          rightThumbX: 0.5, rightThumbY: -0.5,
          leftTrigger: 1, rightTrigger: 0.25, buttons: 0xF0F0,
        ),
      );

      final parsed = ControllerState.fromBytes(state.toBytes());
      expect(parsed.toBytes(), state.toBytes());
      expect(parsed.genericState.buttons, 0xA5A5A5A5);
      expect(parsed.genericState.dpad, 4500);
      expect(parsed.xinputState.buttons, 0xF0F0);
    });

    test('wrong length throws RangeError', () {
      expect(() => ControllerState.fromBytes(Uint8List(0)), throwsRangeError);
      expect(
        () => ControllerState.fromBytes(
          Uint8List(ControllerState.bytesLength + 1),
        ),
        throwsRangeError,
      );
    });
  });

  group('routeTo', () {
    test('each packet dispatches to its router hook', () {
      final router = _FakeRouter();

      const broadcast = BroadcastPacket(1, 'pc');
      broadcast.routeTo(router);
      expect(router.lastCall, 'broadcast');
      expect(router.lastPacket, same(broadcast));

      const req = ConnectRequestPacket(1, 2);
      req.routeTo(router);
      expect(router.lastCall, 'connectRequest');

      const ack = ConnectAcknowledgePacket(2, true);
      ack.routeTo(router);
      expect(router.lastCall, 'connectAcknowledge');

      const data = DataPacket(0, 9, ControllerState.neutral);
      data.routeTo(router);
      expect(router.lastCall, 'data');

      const heartbeat = HeartbeatPacket(10);
      heartbeat.routeTo(router);
      expect(router.lastCall, 'heartbeat');

      const conflict = IdConflictPacket(11);
      conflict.routeTo(router);
      expect(router.lastCall, 'idConflict');

      const disconnect = DisconnectPacket(12);
      disconnect.routeTo(router);
      expect(router.lastCall, 'disconnect');
    });
  });
}
