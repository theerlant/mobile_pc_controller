import 'dart:convert';
import 'dart:typed_data';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/src/generic_state.dart';
import 'package:core/controller_state/src/xinput_state.dart';
import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/config_packets.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/heartbeat_packet.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/network_packet/packets/ping_packets.dart';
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
  void onConnectFinal(ConnectFinalPacket packet) {
    lastCall = 'connectFinal';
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
  void onPing(PingPacket packet) {
    lastCall = 'ping';
    lastPacket = packet;
  }

  @override
  void onPong(PongPacket packet) {
    lastCall = 'pong';
    lastPacket = packet;
  }

  @override
  void onConfig(ConfigPacket packet) {
    lastCall = 'config';
    lastPacket = packet;
  }

  @override
  void onConfigAck(ConfigAckPacket packet) {
    lastCall = 'configAck';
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
      expect(packetTypeConnFinal, 7);
      expect(packetTypePing, 8);
      expect(packetTypePong, 9);
      expect(packetTypeConfig, 10);
      expect(packetTypeConfigAck, 11);
      expect(packetTypeDisconnect, 255);
    });
  });

  group('header', () {
    test('every packet starts with [packetType, version]', () {
      final packets = <NetworkPacket>[
        const BroadcastPacket(1, 'a'),
        const ConnectRequestPacket(1, 2, 3, 'phone', 4),
        const ConnectAcknowledgePacket.deny(2),
        const ConnectFinalPacket(2, true),
        const DataPacket(0, 3, ControllerState.neutral),
        const HeartbeatPacket(4),
        const PingPacket(4, 1, 100),
        const PongPacket(4, 1, 100, 150),
        ConfigPacket(4, 5, 120),
        ConfigAckPacket(5, 120, true),
        const IdConflictPacket(5),
        const DisconnectPacket(6),
      ];
      final expectedTypes = [
        packetTypeBroadcast,
        packetTypeConnReq,
        packetTypeConnAck,
        packetTypeConnFinal,
        packetTypeData,
        packetTypeHeartbeat,
        packetTypePing,
        packetTypePong,
        packetTypeConfig,
        packetTypeConfigAck,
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
    test('payload layout is [targetId][requestId][requesterId][token][namelen][name]', () {
      const packet = ConnectRequestPacket(
        0x11111111,
        0x22222222,
        0x33333333,
        'phone',
        0x44444444,
      );
      final buffer = packet.toBuffer();

      // 2 header + (16 + 1 + 5) payload + 32 hash.
      expect(buffer.length, 2 + 22 + 32);
      final view = ByteData.sublistView(buffer, 2, 2 + 17);
      expect(view.getUint32(0, Endian.little), 0x11111111);
      expect(view.getUint32(4, Endian.little), 0x22222222);
      expect(view.getUint32(8, Endian.little), 0x33333333);
      expect(view.getUint32(12, Endian.little), 0x44444444);
      expect(view.getUint8(16), 5);
      expect(buffer.sublist(2 + 17, 2 + 22), utf8.encode('phone'));
    });

    test('round-trip preserves ids, token, and name', () {
      const packet = ConnectRequestPacket(
        12345678,
        87654321,
        13579,
        'my phone',
        0x0BADF00D,
      );
      final buffer = packet.toBuffer();
      final payload = Uint8List.sublistView(buffer, 2, buffer.length - 32);

      final parsed = ConnectRequestPacket.fromBytes(payload);
      expect(parsed.targetId, 12345678);
      expect(parsed.requestId, 87654321);
      expect(parsed.requesterId, 13579);
      expect(parsed.requesterName, 'my phone');
      expect(parsed.sessionToken, 0x0BADF00D);
      expect(parsed.packetType, packetTypeConnReq);
    });

    test('long names truncate to maxDeviceNameLength bytes', () {
      final long = 'p' * (maxDeviceNameLength + 10);
      final packet = ConnectRequestPacket(1, 2, 3, long, 4);
      final buffer = packet.toBuffer();
      final payload = Uint8List.sublistView(buffer, 2, buffer.length - 32);

      final parsed = ConnectRequestPacket.fromBytes(payload);
      expect(parsed.requesterName, 'p' * maxDeviceNameLength);
    });

    test('legacy request without encCode has null compareCode', () {
      const packet = ConnectRequestPacket(1, 2, 3, 'phone', 4);
      expect(packet.encCode, isNull);
      expect(packet.compareCode, isNull);
      // Wire length unchanged: 2 header + 22 payload + 32 hash.
      expect(packet.toBuffer().length, 2 + 22 + 32);
    });

    test('obscure/reveal round-trips codes including leading zeros', () {
      for (final code in ['000000', '000007', '123456', '999999']) {
        const requestId = 0x22222222;
        const sessionToken = 0x44444444;
        final enc = ConnectRequestPacket.obscureCode(
          code,
          requestId,
          sessionToken,
        );
        final packet = ConnectRequestPacket(
          1,
          requestId,
          3,
          'phone',
          sessionToken,
          encCode: enc,
        );
        expect(packet.compareCode, code);

        final buffer = packet.toBuffer();
        // 2 header + (16 + 1 + 5 + 4) payload + 32 hash.
        expect(buffer.length, 2 + 26 + 32);
        final payload = Uint8List.sublistView(buffer, 2, buffer.length - 32);
        final parsed = ConnectRequestPacket.fromBytes(payload);
        expect(parsed.encCode, enc);
        expect(parsed.compareCode, code);
      }
    });

    test('obscureCode rejects malformed codes', () {
      expect(
        () => ConnectRequestPacket.obscureCode('12345', 1, 2),
        throwsArgumentError,
      );
      expect(
        () => ConnectRequestPacket.obscureCode('abcdef', 1, 2),
        throwsArgumentError,
      );
    });

    test('tampered encCode decoding out of range yields null compareCode', () {
      // Decoding to exactly 1000000 is out of the 6-digit range.
      final pad = HashedPacket.pairingPad(7, 8);
      final packet = ConnectRequestPacket(
        1,
        7,
        3,
        'phone',
        8,
        encCode: pad ^ 1000000,
      );
      expect(packet.compareCode, isNull);
    });

    test('payload with wrong length throws RangeError', () {
      expect(
        () => ConnectRequestPacket.fromBytes(Uint8List(0)),
        throwsRangeError,
      );
      expect(
        () => ConnectRequestPacket.fromBytes(Uint8List(16)),
        throwsRangeError,
      );
      // Declared name length longer than the actual bytes.
      expect(
        () => ConnectRequestPacket.fromBytes(
          Uint8List.fromList([...List.filled(16, 0), 5, 1, 2]),
        ),
        throwsRangeError,
      );
      // Trailing garbage after the name.
      expect(
        () => ConnectRequestPacket.fromBytes(
          Uint8List.fromList([...List.filled(16, 0), 0, 0xFF]),
        ),
        throwsRangeError,
      );
    });
  });

  group('ConnectAcknowledgePacket', () {
    test('deny payload layout is [requestId le32][status u8=0]', () {
      const deny = ConnectAcknowledgePacket.deny(0x13579BDF);
      expect(deny.status, isFalse);
      expect(deny.codeHash, isNull);

      final buffer = deny.toBuffer();
      expect(buffer.length, 2 + 5 + 32);
      final view = ByteData.sublistView(buffer, 2, 2 + 5);
      expect(view.getUint32(0, Endian.little), 0x13579BDF);
      expect(view.getUint8(4), 0);
    });

    test('verify payload layout is [requestId][status u8=1][codeHash 32B]', () {
      final hash = Uint8List.fromList(List.generate(32, (i) => i));
      final verify = ConnectAcknowledgePacket.verify(
        requestId: 0x13579BDF,
        codeHash: hash,
      );
      expect(verify.status, isTrue);

      final buffer = verify.toBuffer();
      expect(buffer.length, 2 + 5 + 32 + 32);
      final view = ByteData.sublistView(buffer, 2, 2 + 5);
      expect(view.getUint32(0, Endian.little), 0x13579BDF);
      expect(view.getUint8(4), 1);
      expect(buffer.sublist(2 + 5, 2 + 5 + 32), hash);
    });

    test('verify rejects non-32-byte hashes', () {
      expect(
        () => ConnectAcknowledgePacket.verify(
          requestId: 1,
          codeHash: Uint8List(31),
        ),
        throwsArgumentError,
      );
    });

    test('round-trip preserves deny and verify forms', () {
      const deny = ConnectAcknowledgePacket.deny(99990000);
      final denyParsed = ConnectAcknowledgePacket.fromBytes(
        Uint8List.sublistView(deny.toBuffer(), 2, deny.toBuffer().length - 32),
      );
      expect(denyParsed.requestId, 99990000);
      expect(denyParsed.status, isFalse);
      expect(denyParsed.codeHash, isNull);
      expect(denyParsed.packetType, packetTypeConnAck);

      final hash = Uint8List.fromList(List.generate(32, (i) => 255 - i));
      final verify = ConnectAcknowledgePacket.verify(
        requestId: 99990000,
        codeHash: hash,
      );
      final verifyParsed = ConnectAcknowledgePacket.fromBytes(
        Uint8List.sublistView(
          verify.toBuffer(),
          2,
          verify.toBuffer().length - 32,
        ),
      );
      expect(verifyParsed.requestId, 99990000);
      expect(verifyParsed.status, isTrue);
      expect(verifyParsed.codeHash, hash);
    });

    test('payload with wrong length or mismatched status throws RangeError', () {
      expect(
        () => ConnectAcknowledgePacket.fromBytes(Uint8List(0)),
        throwsRangeError,
      );
      expect(
        () => ConnectAcknowledgePacket.fromBytes(Uint8List(8)),
        throwsRangeError,
      );
      // Deny length carrying accept status.
      expect(
        () => ConnectAcknowledgePacket.fromBytes(
          Uint8List.fromList([1, 2, 3, 4, 1]),
        ),
        throwsRangeError,
      );
      // Verify length carrying deny status.
      expect(
        () => ConnectAcknowledgePacket.fromBytes(
          Uint8List.fromList([...List.filled(4, 0), 0, ...List.filled(32, 0)]),
        ),
        throwsRangeError,
      );
    });
  });

  group('ConnectFinalPacket', () {
    test('payload layout is [requestId le32][accepted u8]', () {
      for (final accepted in [true, false]) {
        final packet = ConnectFinalPacket(0x13579BDF, accepted);
        final buffer = packet.toBuffer();
        expect(buffer.length, 2 + 5 + 32);
        final view = ByteData.sublistView(buffer, 2, 2 + 5);
        expect(view.getUint32(0, Endian.little), 0x13579BDF);
        expect(view.getUint8(4), accepted ? 1 : 0);

        final parsed = ConnectFinalPacket.fromBytes(
          Uint8List.sublistView(buffer, 2, buffer.length - 32),
        );
        expect(parsed.requestId, 0x13579BDF);
        expect(parsed.accepted, accepted);
        expect(parsed.packetType, packetTypeConnFinal);
      }
    });

    test('payload with wrong length throws RangeError', () {
      expect(() => ConnectFinalPacket.fromBytes(Uint8List(0)), throwsRangeError);
      expect(() => ConnectFinalPacket.fromBytes(Uint8List(4)), throwsRangeError);
      expect(() => ConnectFinalPacket.fromBytes(Uint8List(6)), throwsRangeError);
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

    test('payload layout is [sequence le64][sessionToken le32][state bytes]',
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

    test('round-trip preserves sequence, sessionToken, and controller state', () {
      final state = customState();
      final packet = DataPacket(0x0102030405060708, 0x0BADF00D, state);
      final buffer = packet.toBuffer();
      final parsed = DataPacket.fromBytes(
        Uint8List.sublistView(buffer, 2, buffer.length - 32),
      );

      expect(parsed.sequence, 0x0102030405060708);
      expect(parsed.sessionToken, 0x0BADF00D);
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
    test('payload layout is [sessionToken le32]', () {
      const packet = HeartbeatPacket(0x13579BDF);
      final buffer = packet.toBuffer();
      expect(buffer.length, 2 + 4 + 32);

      final view = ByteData.sublistView(buffer, 2, 2 + 4);
      expect(view.getUint32(0, Endian.little), 0x13579BDF);
    });

    test('round-trip preserves sessionToken', () {
      const packet = HeartbeatPacket(42424242);
      final buffer = packet.toBuffer();
      final parsed = HeartbeatPacket.fromBytes(
        Uint8List.sublistView(buffer, 2, buffer.length - 32),
      );
      expect(parsed.sessionToken, 42424242);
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
    test('payload layout is [sessionToken le32]', () {
      const packet = DisconnectPacket(0x13579BDF);
      final buffer = packet.toBuffer();
      expect(buffer.length, 2 + 4 + 32);

      final view = ByteData.sublistView(buffer, 2, 2 + 4);
      expect(view.getUint32(0, Endian.little), 0x13579BDF);
    });

    test('round-trip preserves sessionToken', () {
      const packet = DisconnectPacket(77770000);
      final buffer = packet.toBuffer();
      final parsed = DisconnectPacket.fromBytes(
        Uint8List.sublistView(buffer, 2, buffer.length - 32),
      );
      expect(parsed.sessionToken, 77770000);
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

  group('PingPong packets', () {
    test('round-trip preserves token, id, and timestamps', () {
      const ping = PingPacket(77, 9, 123456789, clockOffsetUs: -4242);
      final pingParsed = PingPacket.fromBytes(
        Uint8List.sublistView(ping.toBuffer(), 2, ping.toBuffer().length - 32),
      );
      expect(pingParsed.sessionToken, 77);
      expect(pingParsed.pingId, 9);
      expect(pingParsed.tSendUs, 123456789);
      expect(pingParsed.clockOffsetUs, -4242);

      const pong = PongPacket(77, 9, 123456789, 123457789);
      final pongParsed = PongPacket.fromBytes(
        Uint8List.sublistView(pong.toBuffer(), 2, pong.toBuffer().length - 32),
      );
      expect(pongParsed.sessionToken, 77);
      expect(pongParsed.pingId, 9);
      expect(pongParsed.tSendUs, 123456789);
      expect(pongParsed.tRecvUs, 123457789);
    });

    test('wrong payload length throws RangeError', () {
      expect(() => PingPacket.fromBytes(Uint8List(23)), throwsRangeError);
      expect(() => PingPacket.fromBytes(Uint8List(25)), throwsRangeError);
      expect(() => PongPacket.fromBytes(Uint8List(23)), throwsRangeError);
      expect(() => PongPacket.fromBytes(Uint8List(25)), throwsRangeError);
    });
  });

  group('ConfigPackets', () {
    test('supported set is exactly 60, 90, 120', () {
      expect(supportedFeedRates, [60, 90, 120]);
      expect(isSupportedFeedRate(60), isTrue);
      expect(isSupportedFeedRate(90), isTrue);
      expect(isSupportedFeedRate(120), isTrue);
      expect(isSupportedFeedRate(30), isFalse);
      expect(isSupportedFeedRate(240), isFalse);
    });

    test('round-trip preserves token, request id, and rate', () {
      final config = ConfigPacket(77, 9, 90);
      final configParsed = ConfigPacket.fromBytes(
        Uint8List.sublistView(
          config.toBuffer(),
          2,
          config.toBuffer().length - 32,
        ),
      );
      expect(configParsed.sessionToken, 77);
      expect(configParsed.requestId, 9);
      expect(configParsed.rateHz, 90);

      final ack = ConfigAckPacket(9, 90, true);
      final ackParsed = ConfigAckPacket.fromBytes(
        Uint8List.sublistView(ack.toBuffer(), 2, ack.toBuffer().length - 32),
      );
      expect(ackParsed.requestId, 9);
      expect(ackParsed.rateHz, 90);
      expect(ackParsed.accepted, isTrue);
    });

    test('unsupported rates throw', () {
      expect(() => ConfigPacket(1, 2, 240), throwsArgumentError);
      expect(() => ConfigAckPacket(2, 30, true), throwsArgumentError);
      expect(
        () => ConfigPacket.fromBytes(
          Uint8List.sublistView(
            ByteData(10)
              ..setUint32(0, 1, Endian.little)
              ..setUint32(4, 2, Endian.little)
              ..setUint16(8, 240, Endian.little),
          ).buffer.asUint8List(),
        ),
        throwsRangeError,
      );
      expect(
        () => ConfigPacket.fromBytes(Uint8List(9)),
        throwsRangeError,
      );
      expect(
        () => ConfigAckPacket.fromBytes(Uint8List(8)),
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

      const req = ConnectRequestPacket(1, 2, 3, 'phone', 4);
      req.routeTo(router);
      expect(router.lastCall, 'connectRequest');

      const ack = ConnectAcknowledgePacket.deny(2);
      ack.routeTo(router);
      expect(router.lastCall, 'connectAcknowledge');

      const fin = ConnectFinalPacket(2, true);
      fin.routeTo(router);
      expect(router.lastCall, 'connectFinal');

      const data = DataPacket(0, 9, ControllerState.neutral);
      data.routeTo(router);
      expect(router.lastCall, 'data');

      const heartbeat = HeartbeatPacket(10);
      heartbeat.routeTo(router);
      expect(router.lastCall, 'heartbeat');

      const ping = PingPacket(10, 1, 123456789);
      ping.routeTo(router);
      expect(router.lastCall, 'ping');
      expect(router.lastPacket, same(ping));

      const pong = PongPacket(10, 1, 123456789, 123457789);
      pong.routeTo(router);
      expect(router.lastCall, 'pong');
      expect(router.lastPacket, same(pong));

      final config = ConfigPacket(10, 2, 60);
      config.routeTo(router);
      expect(router.lastCall, 'config');
      expect(router.lastPacket, same(config));

      final configAck = ConfigAckPacket(2, 60, true);
      configAck.routeTo(router);
      expect(router.lastCall, 'configAck');
      expect(router.lastPacket, same(configAck));

      const conflict = IdConflictPacket(11);
      conflict.routeTo(router);
      expect(router.lastCall, 'idConflict');

      const disconnect = DisconnectPacket(12);
      disconnect.routeTo(router);
      expect(router.lastCall, 'disconnect');
    });
  });
}
