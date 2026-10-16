import 'dart:convert';
import 'dart:typed_data';

import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/utils/fixed_time_list_equals.dart';
import 'package:core/controller_state/controller_state.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tests for the [HashedPacket] sha256 logic and [fixedTimeListEquals].
///
/// Hashed wire format: 2-byte header + payload + 32-byte
/// `sha256(payload + magicString)`.
Uint8List _expectedHash(Uint8List payload) {
  final input = BytesBuilder(copy: false)
    ..add(payload)
    ..add(utf8.encode('DEFAULT_NON_SECURE_MAGIC_STRING'));
  return Uint8List.fromList(sha256.convert(input.takeBytes()).bytes);
}

void main() {
  group('HashedPacket.toBuffer', () {
    test('appends a 32-byte hash matching sha256(payload + magic)', () {
      const packet = ConnectRequestPacket(12345678, 11223344, 13579, 'phone', 99990000);
      final buffer = packet.toBuffer();
      final payload = packet.toBufferPayload();

      expect(buffer.length, 2 + payload.length + 32);
      expect(buffer.sublist(0, 2), [packet.packetType, NetworkPacket.version]);
      expect(buffer.sublist(2, 2 + payload.length), payload);
      expect(buffer.sublist(buffer.length - 32), _expectedHash(payload));
    });

    test('different payloads produce different hashes', () {
      const a = ConnectRequestPacket(1, 111, 1, 'a', 1);
      const b = ConnectRequestPacket(1, 112, 1, 'a', 1);
      expect(
        a.toBuffer().sublist(a.toBuffer().length - 32),
        isNot(equals(b.toBuffer().sublist(b.toBuffer().length - 32))),
      );
    });

    test('GeneralPacket (broadcast) has no hash suffix', () {
      const packet = BroadcastPacket(9, 'pc');
      expect(
        packet.toBuffer().length,
        2 + packet.toBufferPayload().length,
      );
    });
  });

  group('HashedPacket.isHashValid', () {
    test('intact buffer validates in both secure and insecure modes', () {
      const packet = ConnectRequestPacket(12345678, 11223344, 13579, 'phone', 99990000);
      final buffer = packet.toBuffer();
      final payload =
          Uint8List.fromList(buffer.sublist(2, buffer.length - 32));
      final parsed = ConnectRequestPacket.fromBytes(payload);

      expect(parsed.isHashValid(buffer), isTrue);
      expect(parsed.isHashValid(buffer, secure: true), isTrue);
    });

    test('flipped payload byte fails validation after re-parsing', () {
      const packet = ConnectRequestPacket(12345678, 11223344, 13579, 'phone', 99990000);
      final tampered = Uint8List.fromList(packet.toBuffer());
      tampered[3] ^= 0xFF; // flip a payload byte, hash stays the same.

      final parsed = ConnectRequestPacket.fromBytes(
        Uint8List.fromList(tampered.sublist(2, tampered.length - 32)),
      );
      expect(parsed.isHashValid(tampered), isFalse);
      expect(parsed.isHashValid(tampered, secure: true), isFalse);
    });

    test('flipped hash byte fails validation', () {
      const packet = ConnectRequestPacket(12345678, 11223344, 13579, 'phone', 99990000);
      final tampered = Uint8List.fromList(packet.toBuffer());
      tampered[tampered.length - 1] ^= 0x01;

      final parsed = ConnectRequestPacket.fromBytes(
        Uint8List.fromList(tampered.sublist(2, tampered.length - 32)),
      );
      expect(parsed.isHashValid(tampered), isFalse);
      expect(parsed.isHashValid(tampered, secure: true), isFalse);
    });

    test('acknowledge accept/deny buffers validate', () {
      final deny = ConnectAcknowledgePacket.deny(55556666);
      final denyBuffer = deny.toBuffer();
      final denyParsed = ConnectAcknowledgePacket.fromBytes(
        Uint8List.fromList(denyBuffer.sublist(2, denyBuffer.length - 32)),
      );
      expect(denyParsed.status, isFalse);
      expect(denyParsed.isHashValid(denyBuffer, secure: true), isTrue);

      final verify = ConnectAcknowledgePacket.verify(
        requestId: 55556666,
        codeHash: Uint8List.fromList(List.generate(32, (i) => i)),
      );
      final verifyBuffer = verify.toBuffer();
      final verifyParsed = ConnectAcknowledgePacket.fromBytes(
        Uint8List.fromList(verifyBuffer.sublist(2, verifyBuffer.length - 32)),
      );
      expect(verifyParsed.status, isTrue);
      expect(verifyParsed.isHashValid(verifyBuffer, secure: true), isTrue);
    });

    test('final buffers validate', () {
      for (final accepted in [true, false]) {
        final packet = ConnectFinalPacket(55556666, accepted);
        final buffer = packet.toBuffer();
        final parsed = ConnectFinalPacket.fromBytes(
          Uint8List.fromList(buffer.sublist(2, buffer.length - 32)),
        );
        expect(parsed.accepted, accepted);
        expect(parsed.isHashValid(buffer, secure: true), isTrue);
      }
    });

    test('data packet hash covers sequence + state bytes', () {
      const data = DataPacket(7, 4321, ControllerState.neutral);
      final buffer = data.toBuffer();
      expect(
        buffer.sublist(buffer.length - 32),
        _expectedHash(data.toBufferPayload()),
      );
      // Flipping the sequence must break the stored hash.
      final tampered = Uint8List.fromList(buffer)..[2] ^= 0xFF;
      expect(
        tampered.sublist(tampered.length - 32),
        isNot(_expectedHash(
          Uint8List.fromList(tampered.sublist(2, tampered.length - 32)),
        )),
      );
    });
  });

  group('fixedTimeListEquals', () {
    test('equal lists are equal, including empty', () {
      expect(fixedTimeListEquals(Uint8List(0), Uint8List(0)), isTrue);
      expect(
        fixedTimeListEquals(
          Uint8List.fromList([1, 2, 3, 250]),
          Uint8List.fromList([1, 2, 3, 250]),
        ),
        isTrue,
      );
    });

    test('single-bit difference returns false', () {
      final a = Uint8List.fromList(List.filled(32, 0xAB));
      final b = Uint8List.fromList(List.filled(32, 0xAB))..[31] ^= 0x01;
      expect(fixedTimeListEquals(a, b), isFalse);
    });

    test('different lengths return false without comparing', () {
      expect(
        fixedTimeListEquals(Uint8List.fromList([1]), Uint8List.fromList([1, 2])),
        isFalse,
      );
    });
  });
}
