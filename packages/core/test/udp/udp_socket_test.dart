import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/src/generic_state.dart';
import 'package:core/controller_state/src/xinput_state.dart';
import 'package:core/network_packet/packet_buffer.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/heartbeat_packet.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_types.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tests for [UdpSocket] plus a connect handshake (request -> acknowledge)
/// over loopback.
///
/// Incoming datagrams are resolved to real packets ([BroadcastPacket],
/// [ConnectRequestPacket], [ConnectAcknowledgePacket], [DataPacket]);
/// unresolvable datagrams (bad version, unknown type, malformed payload,
/// invalid hash) are dropped and never delivered.

Future<RawDatagramSocket> _bindLoopback() =>
    RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);

/// Single-subscription inbox for a [RawDatagramSocket].
///
/// The socket is listened to exactly once for the whole test: re-listening
/// throws, and cancelling the subscription can break later `send` calls on
/// some platforms, so the subscription stays alive until [dispose].
class _DatagramInbox {
  final RawDatagramSocket socket;
  final Queue<Datagram> _queue = Queue<Datagram>();
  final Set<Completer<Datagram>> _waiters = <Completer<Datagram>>{};
  late final StreamSubscription<RawSocketEvent> _sub;

  _DatagramInbox(this.socket) {
    _sub = socket.listen((event) {
      if (event == RawSocketEvent.read) {
        Datagram? dg;
        while ((dg = socket.receive()) != null) {
          final datagram = dg!;
          if (_waiters.isNotEmpty) {
            final waiter = _waiters.first;
            _waiters.remove(waiter);
            waiter.complete(datagram);
          } else {
            _queue.addLast(datagram);
          }
        }
      }
    });
  }

  Future<Datagram> next({Duration timeout = const Duration(seconds: 3)}) {
    if (_queue.isNotEmpty) return Future.value(_queue.removeFirst());
    final completer = Completer<Datagram>();
    _waiters.add(completer);
    return completer.future.timeout(timeout).catchError((Object e) {
      _waiters.remove(completer);
      throw e;
    });
  }

  Future<void> dispose() async {
    for (final waiter in _waiters) {
      if (!waiter.isCompleted) {
        waiter.completeError(StateError('disposed'));
      }
    }
    _waiters.clear();
    await _sub.cancel();
    socket.close();
  }
}

Future<PacketBuffer> _nextBuffer(
  UdpSocket socket, {
  Duration timeout = const Duration(seconds: 3),
}) {
  final completer = Completer<PacketBuffer>();
  socket.listen((buffer) {
    if (!completer.isCompleted) completer.complete(buffer);
  });
  return completer.future.timeout(timeout);
}

void main() {
  group('UdpSocket.create', () {
    test('binds and reports the actual port', () async {
      final a = await UdpSocket.create(0);
      final b = await UdpSocket.create(0);
      try {
        expect(a.port, isNot(0));
        expect(b.port, isNot(0));
        expect(a.port, isNot(b.port));
      } finally {
        a.dispose();
        b.dispose();
      }
    });

    test('bindAny falls back to next port when busy', () async {
      final blocker = await UdpSocket.create(0);
      final fallback = await UdpSocket.bindAny([blocker.port, 0]);
      try {
        expect(fallback.port, isNot(blocker.port));
        expect(fallback.port, isNot(0));
      } finally {
        blocker.dispose();
        fallback.dispose();
      }
    });
  });

  group('UdpSocket.send wire format', () {
    test('broadcast packet arrives with exact bytes', () async {
      final sender = await UdpSocket.create(0);
      final peer = _DatagramInbox(await _bindLoopback());
      try {
        const packet = BroadcastPacket(0x12345678, 'Test Rig');
        expect(
          sender.send(
            packet,
            targetAddress: InternetAddress.loopbackIPv4,
            targetPort: peer.socket.port,
          ),
          isTrue,
        );

        final dg = await peer.next();
        expect(Uint8List.fromList(dg.data), packet.toBuffer());

        final parsed = BroadcastPacket.fromBytes(
          Uint8List.fromList(dg.data.sublist(2)),
        );
        expect(parsed.deviceId, 0x12345678);
        expect(parsed.deviceName, 'Test Rig');
      } finally {
        sender.dispose();
        await peer.dispose();
      }
    });

    test('hashed packets arrive with valid header, payload and hash',
        () async {
      final sender = await UdpSocket.create(0);
      final peer = _DatagramInbox(await _bindLoopback());
      try {
        final packets = <NetworkPacket>[
          const ConnectRequestPacket(12345678, 11223344, 13579, 'phone', 99990000),
          const ConnectAcknowledgePacket.deny(11223344),
          ConnectAcknowledgePacket.verify(
            requestId: 11223344,
            codeHash: Uint8List.fromList(List.generate(32, (i) => i)),
          ),
          const ConnectFinalPacket(11223344, true),
          const ConnectFinalPacket(11223344, false),
          const DataPacket(9, 11223344, ControllerState.neutral),
          const HeartbeatPacket(11223344),
          const IdConflictPacket(12345678),
          const DisconnectPacket(11223344),
        ];
        final expectedTypes = [
          packetTypeConnReq,
          packetTypeConnAck,
          packetTypeConnAck,
          packetTypeConnFinal,
          packetTypeConnFinal,
          packetTypeData,
          packetTypeHeartbeat,
          packetTypeIdConflict,
          packetTypeDisconnect,
        ];

        for (var i = 0; i < packets.length; i++) {
          final packet = packets[i];
          expect(
            sender.send(
              packet,
              targetAddress: InternetAddress.loopbackIPv4,
              targetPort: peer.socket.port,
            ),
            isTrue,
          );

          final dg = await peer.next();
          final buffer = Uint8List.fromList(dg.data);
          expect(buffer, packet.toBuffer());
          expect(buffer[0], expectedTypes[i]);
          expect(buffer[1], NetworkPacket.version);
        }

        // Spot-check hash validation on the data packet bytes.
        final data = packets.whereType<DataPacket>().single;
        expect(data.isHashValid(data.toBuffer(), secure: true), isTrue);
      } finally {
        sender.dispose();
        await peer.dispose();
      }
    });

    test('broadcast() does not throw and returns a bool', () async {
      final sender = await UdpSocket.create(0);
      try {
        expect(
          sender.broadcast(const BroadcastPacket(1, 'pc')),
          isA<bool>(),
        );
      } finally {
        sender.dispose();
      }
    });
  });

  group('UdpSocket.listen and buffering', () {
    test('listen delivers the parsed packet with sender address and port',
        () async {
      final a = await UdpSocket.create(0);
      final b = await UdpSocket.create(0);
      try {
        final received = _nextBuffer(b);
        a.send(
          const BroadcastPacket(5, 'hello'),
          targetAddress: InternetAddress.loopbackIPv4,
          targetPort: b.port,
        );

        final buffer = await received;
        expect(buffer.address.address, InternetAddress.loopbackIPv4.address);
        expect(buffer.port, a.port);

        final packet = buffer.packet;
        expect(packet, isA<BroadcastPacket>());
        packet as BroadcastPacket;
        expect(packet.deviceId, 5);
        expect(packet.deviceName, 'hello');
      } finally {
        a.dispose();
        b.dispose();
      }
    });

    test('datagrams arriving before listen are buffered then drained',
        () async {
      final a = await UdpSocket.create(0);
      final b = await UdpSocket.create(0);
      try {
        for (var i = 0; i < 2; i++) {
          a.send(
            BroadcastPacket(i, 'early $i'),
            targetAddress: InternetAddress.loopbackIPv4,
            targetPort: b.port,
          );
        }
        await Future.delayed(const Duration(milliseconds: 300));

        final received = <PacketBuffer>[];
        b.listen(received.add);
        await Future.delayed(const Duration(milliseconds: 300));

        expect(received, hasLength(2));
        expect(received[0].port, a.port);
        expect(received[1].port, a.port);

        // Buffered datagrams resolve to real packets in send order.
        final first = received[0].packet as BroadcastPacket;
        final second = received[1].packet as BroadcastPacket;
        expect(first.deviceId, 0);
        expect(first.deviceName, 'early 0');
        expect(second.deviceId, 1);
        expect(second.deviceName, 'early 1');
      } finally {
        a.dispose();
        b.dispose();
      }
    });

    test('dropReceivedBuffers clears the backlog', () async {
      final a = await UdpSocket.create(0);
      final b = await UdpSocket.create(0);
      try {
        a.send(
          const BroadcastPacket(1, 'dropped'),
          targetAddress: InternetAddress.loopbackIPv4,
          targetPort: b.port,
        );
        await Future.delayed(const Duration(milliseconds: 300));

        b.dropReceivedBuffers();

        var called = false;
        b.listen((_) => called = true);
        await Future.delayed(const Duration(milliseconds: 300));
        expect(called, isFalse);
      } finally {
        a.dispose();
        b.dispose();
      }
    });

    test('drainReceivedBuffers hands the backlog to a callback', () async {
      final a = await UdpSocket.create(0);
      final b = await UdpSocket.create(0);
      try {
        a.send(
          const BroadcastPacket(1, 'queued'),
          targetAddress: InternetAddress.loopbackIPv4,
          targetPort: b.port,
        );
        await Future.delayed(const Duration(milliseconds: 300));

        final seenPorts = <int>[];
        final seenPackets = <NetworkPacket>[];
        b.drainReceivedBuffers((packet, address, port) {
          seenPackets.add(packet);
          seenPorts.add(port);
        });
        expect(seenPorts, [a.port]);
        final queued = seenPackets.single as BroadcastPacket;
        expect(queued.deviceName, 'queued');
      } finally {
        a.dispose();
        b.dispose();
      }
    });
  });

  group('connect handshake over loopback', () {
    test('request is parsed, ack verify/deny round-trips as packets', () async {
      const targetId = 0x12345678;
      const requestId = 0x0BADF00D;
      const requesterId = 777;
      const sessionToken = 0x13579BDF;

      final client = await UdpSocket.create(0);
      final server = await UdpSocket.create(0);
      try {
        // Server side: record requests and answer verify with a canned hash,
        // deny with a bare deny.
        final serverReceived = <PacketBuffer>[];
        final pendingStatus = Queue<bool>()..addAll([true, false]);
        final cannedHash = Uint8List.fromList(List.generate(32, (i) => i));
        server.listen((buffer) {
          serverReceived.add(buffer);
          final packet = buffer.packet;
          if (packet is ConnectRequestPacket && pendingStatus.isNotEmpty) {
            final accept = pendingStatus.removeFirst();
            server.send(
              accept
                  ? ConnectAcknowledgePacket.verify(
                      requestId: packet.requestId,
                      codeHash: cannedHash,
                    )
                  : ConnectAcknowledgePacket.deny(packet.requestId),
              targetAddress: buffer.address,
              targetPort: buffer.port,
            );
          }
        });

        // First a verify-shaped accept, then a deny.
        final expectedAcks = [true, false];
        for (var i = 0; i < expectedAcks.length; i++) {
          final delivered = _nextBuffer(client);
          expect(
            client.send(
              const ConnectRequestPacket(
                targetId,
                requestId,
                requesterId,
                'phone',
                sessionToken,
              ),
              targetAddress: InternetAddress.loopbackIPv4,
              targetPort: server.port,
            ),
            isTrue,
          );

          final ackBuffer = await delivered;
          expect(ackBuffer.port, server.port);
          final ack = ackBuffer.packet;
          expect(ack, isA<ConnectAcknowledgePacket>());
          ack as ConnectAcknowledgePacket;
          expect(ack.requestId, requestId);
          expect(ack.status, expectedAcks[i]);
          if (expectedAcks[i]) {
            expect(ack.codeHash, cannedHash);
          } else {
            expect(ack.codeHash, isNull);
          }
        }

        // Server saw both requests fully parsed.
        expect(serverReceived, hasLength(2));
        for (final request in serverReceived) {
          expect(request.port, client.port);
          final packet = request.packet;
          expect(packet, isA<ConnectRequestPacket>());
          packet as ConnectRequestPacket;
          expect(packet.targetId, targetId);
          expect(packet.requestId, requestId);
          expect(packet.requesterId, requesterId);
          expect(packet.requesterName, 'phone');
          expect(packet.sessionToken, sessionToken);
        }
      } finally {
        client.dispose();
        server.dispose();
      }
    });

    test('data packet arrives parsed with sequence and state intact',
        () async {
      final sender = await UdpSocket.create(0);
      final receiver = await UdpSocket.create(0);
      try {
        const state = ControllerState(
          genericState: GenericInputState(
            x: 0.5, y: -0.25, z: 0, rx: 0, ry: 0, rz: 1,
            buttons: 3, dpad: 0,
          ),
          xinputState: XInputState(
            leftThumbX: 0.1, leftThumbY: 0.2,
            rightThumbX: 0.3, rightThumbY: 0.4,
            leftTrigger: 0.9, rightTrigger: 0.0, buttons: 0x400,
          ),
        );
        const sequence = 123456789;
        const sessionToken = 0x0BADF00D;

        final received = _nextBuffer(receiver);
        expect(
          sender.send(
            const DataPacket(sequence, sessionToken, state),
            targetAddress: InternetAddress.loopbackIPv4,
            targetPort: receiver.port,
          ),
          isTrue,
        );

        final buffer = await received;
        expect(buffer.port, sender.port);
        final packet = buffer.packet;
        expect(packet, isA<DataPacket>());
        packet as DataPacket;
        expect(packet.sequence, sequence);
        expect(packet.sessionToken, sessionToken);
        expect(packet.stateData.toBytes(), state.toBytes());
      } finally {
        sender.dispose();
        receiver.dispose();
      }
    });

    test('data packet round-trips with sequence and state intact', () async {
      final sender = await UdpSocket.create(0);
      final peer = _DatagramInbox(await _bindLoopback());
      try {
        const packet = DataPacket(123456789, 55, ControllerState.neutral);
        expect(
          sender.send(
            packet,
            targetAddress: InternetAddress.loopbackIPv4,
            targetPort: peer.socket.port,
          ),
          isTrue,
        );

        final dg = await peer.next();
        final buffer = Uint8List.fromList(dg.data);
        expect(buffer[0], packetTypeData);

        final view = ByteData.sublistView(buffer, 2, 2 + 8 + 4);
        expect(view.getUint64(0, Endian.little), 123456789);
        expect(view.getUint32(8, Endian.little), 55);
        expect(
          buffer.sublist(2 + 8 + 4, buffer.length - 32),
          ControllerState.neutral.toBytes(),
        );
        expect(packet.isHashValid(buffer, secure: true), isTrue);
      } finally {
        sender.dispose();
        await peer.dispose();
      }
    });

    test('unresolvable datagrams are dropped and never delivered', () async {
      final socket = await UdpSocket.create(0);
      final raw = await _bindLoopback();
      try {
        var calls = 0;
        socket.listen((_) => calls++);

        Future<int> sendRaw(Uint8List bytes) async =>
            raw.send(bytes, InternetAddress.loopbackIPv4, socket.port);

        // Garbage, truncated, bad version, tampered payload.
        expect(await sendRaw(Uint8List.fromList([1, 2, 3])), 3);
        expect(await sendRaw(Uint8List.fromList([packetTypeConnReq, 1, 2])), 3);

        final badVersion =
            Uint8List.fromList(const BroadcastPacket(1, 'pc').toBuffer())
              ..[1] = NetworkPacket.version + 1;
        expect(await sendRaw(badVersion), badVersion.length);

        final tampered =
            Uint8List.fromList(
              const ConnectRequestPacket(
                1,
                2,
                3,
                'phone',
                4,
              ).toBuffer(),
            )
              ..[2] ^= 0xFF;
        expect(await sendRaw(tampered), tampered.length);

        await Future.delayed(const Duration(milliseconds: 300));
        expect(calls, 0);

        // The socket still delivers valid packets afterwards.
        final delivered = _nextBuffer(socket);
        final valid = const BroadcastPacket(9, 'still-alive').toBuffer();
        expect(await sendRaw(valid), valid.length);

        final buffer = await delivered;
        final packet = buffer.packet as BroadcastPacket;
        expect(packet.deviceId, 9);
        expect(packet.deviceName, 'still-alive');
      } finally {
        socket.dispose();
        raw.close();
      }
    });
  });
}
