import 'dart:async';
import 'dart:io';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/config_packets.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/heartbeat_packet.dart';
import 'package:core/network_packet/packets/ping_packets.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:core/utils/pairing.dart';
import 'package:desktop_client/services/client.dart';
import 'package:flutter_test/flutter_test.dart';

Future<T> _must<T>(Future<T> future, String what) => future.timeout(
  const Duration(seconds: 5),
  onTimeout: () => throw TimeoutException('timed out waiting for $what'),
);

Future<UdpSocket> _startMobile() async {
  final mobile = await UdpSocket.create(0);
  addTearDown(mobile.dispose);
  return mobile;
}

/// Pair [client] with a raw mobile socket using the typed-code fallback.
Future<void> _pair(
  Client client,
  UdpSocket mobile, {
  int requestId = 424242,
  int sessionToken = 0x0BADF00D,
  int mobileDeviceId = 31337,
  String mobileDeviceName = 'test-phone',
  String code = '123456',
}) async {
  final pending = Completer<void>();
  client.onPendingConnection = (_) {
    if (!pending.isCompleted) pending.complete();
  };
  mobile.send(
    ConnectRequestPacket(
      client.deviceId,
      requestId,
      mobileDeviceId,
      mobileDeviceName,
      sessionToken,
    ),
    targetAddress: InternetAddress.loopbackIPv4,
    targetPort: client.port,
  );
  await _must(pending.future, 'pending request');
  expect(client.verifyCode(code), isTrue);

  final connected = Completer<void>();
  client.onConnected = (_) {
    if (!connected.isCompleted) connected.complete();
  };
  mobile.send(
    ConnectFinalPacket(requestId, true),
    targetAddress: InternetAddress.loopbackIPv4,
    targetPort: client.port,
  );
  await _must(connected.future, 'session established');
}

void main() {
  test(
    'Client pairing handshake + data flow + identity over loopback',
    () async {
      final client = await Client.create(
        port: 0,
        deviceName: 'Test PC',
        config: const ClientConfig(
          heartbeatTimeout: Duration(seconds: 30),
          broadcastInterval: Duration(hours: 1),
        ),
      );
      addTearDown(client.dispose);

      final mobile = await _startMobile();

      // Mobile side: capture verifies and finals flow through here.
      final verifyCompleter = Completer<ConnectAcknowledgePacket>();
      final received = <Object>[];
      mobile.listen((buffer) {
        final p = buffer.packet;
        received.add(p);
        if (p is ConnectAcknowledgePacket &&
            p.status &&
            !verifyCompleter.isCompleted) {
          verifyCompleter.complete(p);
        }
      });

      // 1. Wrong target id is ignored.
      final pendingCompleter = Completer<void>();
      client.onPendingConnection = (_) {
        if (!pendingCompleter.isCompleted) pendingCompleter.complete();
      };
      mobile.send(
        const ConnectRequestPacket(0xDEADBEEF, 11, 22, 'phone', 33),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      await Future.delayed(const Duration(milliseconds: 300));
      expect(client.pendingRequest, isNull);

      // 2. Correct request surfaces as pending with requester identity.
      const requestId = 424242;
      const sessionToken = 0x0BADF00D;
      mobile.send(
        ConnectRequestPacket(
          client.deviceId,
          requestId,
          31337,
          'test-phone',
          sessionToken,
        ),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      await _must(pendingCompleter.future, 'pending request');
      expect(client.pendingRequest?.requestId, requestId);
      expect(client.pendingRequest?.mobileDeviceId, 31337);
      expect(client.pendingRequest?.mobileDeviceName, 'test-phone');
      expect(client.pendingRequest?.sessionToken, sessionToken);
      expect(client.isVerifying, isFalse);

      // 3. Malformed codes are rejected locally without sending.
      final sentBefore = received.length;
      expect(client.verifyCode('abc'), isFalse);
      expect(client.verifyCode('12345'), isFalse);
      expect(client.verifyCode(''), isFalse);
      await Future.delayed(const Duration(milliseconds: 300));
      expect(received.length, sentBefore);
      expect(client.pendingRequest, isNotNull);
      expect(client.isVerifying, isFalse);

      // 4. Well-formed code submits a hash proof, never the code.
      expect(client.verifyCode('123456'), isTrue);
      expect(client.isVerifying, isTrue);
      final verify = await _must(verifyCompleter.future, 'verify ack');
      expect(verify.requestId, requestId);
      expect(verify.status, isTrue);
      expect(verify.codeHash, pairingCodeHash('123456', requestId));
      // Still pending: only the mobile's Final establishes the session.
      expect(client.pendingRequest, isNotNull);
      expect(client.isConnected, isFalse);

      // 5. Mobile rejects -> pending cleared, not connected.
      final rejectedCompleter = Completer<void>();
      client.onCodeRejected = () {
        if (!rejectedCompleter.isCompleted) rejectedCompleter.complete();
      };
      mobile.send(
        const ConnectFinalPacket(requestId, false),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      await _must(rejectedCompleter.future, 'code rejection');
      expect(client.pendingRequest, isNull);
      expect(client.isVerifying, isFalse);
      expect(client.isConnected, isFalse);

      // 6. Fresh request + verify + Final(accept) establishes the session.
      const requestId2 = 777001;
      const sessionToken2 = 0x13579BDF;
      final pending2 = Completer<void>();
      client.onPendingConnection = (_) {
        if (!pending2.isCompleted) pending2.complete();
      };
      mobile.send(
        ConnectRequestPacket(
          client.deviceId,
          requestId2,
          31337,
          'test-phone',
          sessionToken2,
        ),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      await _must(pending2.future, 'second pending request');
      expect(client.verifyCode('654321'), isTrue);
      final connectedCompleter = Completer<void>();
      client.onConnected = (_) {
        if (!connectedCompleter.isCompleted) connectedCompleter.complete();
      };
      mobile.send(
        const ConnectFinalPacket(requestId2, true),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      await _must(connectedCompleter.future, 'session established');
      expect(client.isConnected, isTrue);
      expect(client.pendingRequest, isNull);
      expect(client.isVerifying, isFalse);
      expect(client.connectedPeer?.sessionToken, sessionToken2);
      expect(client.connectedPeer?.deviceName, 'test-phone');

      // 7. Data with wrong token ignored; correct token reaches onState.
      final stateCompleter = Completer<ControllerState>();
      client.onState = (s) {
        if (!stateCompleter.isCompleted) stateCompleter.complete(s);
      };
      mobile.send(
        const DataPacket(1, 999999, ControllerState.neutral),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      await Future.delayed(const Duration(milliseconds: 300));
      expect(stateCompleter.isCompleted, isFalse);

      mobile.send(
        const DataPacket(1, sessionToken2, ControllerState.neutral),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      final state = await _must(stateCompleter.future, 'valid data');
      // NOTE: GenericInputState has no == override, so compare wire bytes.
      expect(state.toBytes(), ControllerState.neutral.toBytes());

      // 8. Stale sequence rejected.
      var calls = 0;
      client.onState = (_) => calls++;
      mobile.send(
        const DataPacket(1, sessionToken2, ControllerState.neutral),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      await Future.delayed(const Duration(milliseconds: 300));
      expect(calls, 0);

      // 9. Heartbeat keeps alive; remote disconnect tears down with a reason.
      mobile.send(
        HeartbeatPacket(sessionToken2),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      await Future.delayed(const Duration(milliseconds: 200));

      final discReason = Completer<SessionEndReason>();
      client.onDisconnected = discReason.complete;
      mobile.send(
        DisconnectPacket(sessionToken2),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      expect(
        await _must(discReason.future, 'disconnect'),
        SessionEndReason.remote,
      );
      expect(client.isConnected, isFalse);

      // 10. Identity update: rename applies, blank ignored, regen fires hook.
      client.updateIdentity(deviceName: 'Renamed PC');
      expect(client.deviceName, 'Renamed PC');
      client.updateIdentity(deviceName: '   ');
      expect(client.deviceName, 'Renamed PC');
      client.deviceName = 'Setter PC';
      expect(client.deviceName, 'Setter PC');

      final regenCompleter = Completer<int>();
      client.onIdRegenerated = (id) {
        if (!regenCompleter.isCompleted) regenCompleter.complete(id);
      };
      final oldId = client.deviceId;
      client.updateIdentity(regenerateId: true);
      expect(await _must(regenCompleter.future, 'id regen'), isNot(oldId));
      expect(client.deviceId, isNot(oldId));

      // 11. While broadcasting, a rename rebroadcasts immediately (the long
      // interval proves it is not the periodic broadcast).
      final broadcasts = <BroadcastPacket>[];
      final mobile2 = await _startMobile();
      mobile2.listen((buffer) {
        final p = buffer.packet;
        if (p is BroadcastPacket) broadcasts.add(p);
      });
      client.startBroadcasting(targetPort: mobile2.port);
      try {
        await _must(
          Future.doWhile(() async {
            await Future.delayed(const Duration(milliseconds: 50));
            return broadcasts.isEmpty;
          }),
          'first broadcast',
        );
        client.updateIdentity(deviceName: 'Immediate PC');
        await _must(
          Future.doWhile(() async {
            await Future.delayed(const Duration(milliseconds: 50));
            return broadcasts.length < 2;
          }),
          'immediate rebroadcast',
        );
        expect(broadcasts.last.deviceName, 'Immediate PC');
        expect(broadcasts.last.deviceId, client.deviceId);
      } finally {
        client.stopBroadcasting();
      }
    },
  );

  test('deny rejects without typing and sends no disconnect', () async {
    final client = await Client.create(port: 0, deviceName: 'Test PC');
    addTearDown(client.dispose);
    final mobile = await _startMobile();

    final acks = <ConnectAcknowledgePacket>[];
    var others = 0;
    mobile.listen((buffer) {
      final p = buffer.packet;
      if (p is ConnectAcknowledgePacket) {
        acks.add(p);
      } else {
        others++;
      }
    });

    final pending = Completer<void>();
    client.onPendingConnection = (_) {
      if (!pending.isCompleted) pending.complete();
    };
    mobile.send(
      ConnectRequestPacket(client.deviceId, 99, 7, 'phone', 1234),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: client.port,
    );
    await _must(pending.future, 'pending request');

    expect(client.denyPendingConnection(), isTrue);
    await _must(
      Future.doWhile(() async {
        await Future.delayed(const Duration(milliseconds: 50));
        return acks.isEmpty;
      }),
      'deny ack',
    );
    expect(acks.single.requestId, 99);
    expect(acks.single.status, isFalse);
    await Future.delayed(const Duration(milliseconds: 300));
    // Bare deny only: no disconnect teardown without a prior verify.
    expect(others, 0);
    expect(client.pendingRequest, isNull);
    expect(client.denyPendingConnection(), isFalse);
  });

  test('ping is answered immediately with an echoed pong', () async {
    final client = await Client.create(port: 0, deviceName: 'Test PC');
    addTearDown(client.dispose);
    final mobile = await _startMobile();

    final pongCompleter = Completer<PongPacket>();
    mobile.listen((buffer) {
      final p = buffer.packet;
      if (p is PongPacket && !pongCompleter.isCompleted) {
        pongCompleter.complete(p);
      }
    });

    const sessionToken = 0xABCD1234;
    await _pair(client, mobile, sessionToken: sessionToken);

    // Ping from the session: pong echoes id + send timestamp.
    const tSend = 987654321;
    mobile.send(
      const PingPacket(sessionToken, 7, tSend),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: client.port,
    );
    final pong = await _must(pongCompleter.future, 'pong reply');
    expect(pong.sessionToken, sessionToken);
    expect(pong.pingId, 7);
    expect(pong.tSendUs, tSend);
    expect(pong.tRecvUs, greaterThanOrEqualTo(0));

    // Five probes with staggered targets (10ms..50ms): the reported
    // one-way is the mean (~30ms), proving rolling averaging.
    final oneWays = <int>[];
    client.onLatency = oneWays.add;
    for (var i = 0; i < 5; i++) {
      final target = 10000 * (i + 1);
      final tSendN = DateTime.now().microsecondsSinceEpoch - 100000;
      final offsetN = DateTime.now().microsecondsSinceEpoch - tSendN - target;
      mobile.send(
        PingPacket(sessionToken, 10 + i, tSendN, clockOffsetUs: offsetN),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      await Future.delayed(const Duration(milliseconds: 20));
    }
    await _must(
      Future.doWhile(() async {
        await Future.delayed(const Duration(milliseconds: 20));
        return oneWays.length < 5;
      }),
      'averaged one-way estimates',
    );
    expect(client.lastOneWayUs, oneWays.last);
    expect(client.lastOneWayUs!, greaterThan(15000));
    expect(client.lastOneWayUs!, lessThan(45000));

    // Ping with a foreign token is ignored (no pong for it; a late pong
    // for the previous ping may still land and is filtered by id).
    final pongIds = <int>[];
    mobile.listen((buffer) {
      final p = buffer.packet;
      if (p is PongPacket) pongIds.add(p.pingId);
    });
    mobile.send(
      const PingPacket(1, 8, tSend),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: client.port,
    );
    await Future.delayed(const Duration(milliseconds: 300));
    expect(pongIds.where((id) => id == 8), isEmpty);
  });

  test('wildcard targetId 0 surfaces pending for manual-IP connects', () async {
    final client = await Client.create(port: 0, deviceName: 'Test PC');
    addTearDown(client.dispose);
    final mobile = await _startMobile();

    final pendingCompleter = Completer<void>();
    client.onPendingConnection = (_) {
      if (!pendingCompleter.isCompleted) pendingCompleter.complete();
    };
    mobile.send(
      const ConnectRequestPacket(0, 31337, 7, 'phone', 1234),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: client.port,
    );
    await _must(pendingCompleter.future, 'wildcard pending request');
    expect(client.pendingRequest?.requestId, 31337);
    expect(client.pendingRequest?.compareCode, isNull);
  });

  test('compare request decodes and one-tap Match verifies', () async {
    final client = await Client.create(port: 0, deviceName: 'Test PC');
    addTearDown(client.dispose);
    final mobile = await _startMobile();

    final verifyCompleter = Completer<ConnectAcknowledgePacket>();
    mobile.listen((buffer) {
      final p = buffer.packet;
      if (p is ConnectAcknowledgePacket &&
          p.status &&
          !verifyCompleter.isCompleted) {
        verifyCompleter.complete(p);
      }
    });

    const requestId = 50505;
    const sessionToken = 0xC0FFEE;
    const code = '040717';
    final pendingCompleter = Completer<void>();
    client.onPendingConnection = (_) {
      if (!pendingCompleter.isCompleted) pendingCompleter.complete();
    };
    mobile.send(
      ConnectRequestPacket(
        client.deviceId,
        requestId,
        31337,
        'test-phone',
        sessionToken,
        encCode: ConnectRequestPacket.obscureCode(
          code,
          requestId,
          sessionToken,
        ),
      ),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: client.port,
    );
    await _must(pendingCompleter.future, 'compare pending request');
    expect(client.pendingRequest?.compareCode, code);
    expect(client.isVerifying, isFalse);

    // One tap, no typing: sends the same hash proof the mobile expects.
    expect(client.acceptCompare(), isTrue);
    expect(client.isVerifying, isTrue);
    final verify = await _must(verifyCompleter.future, 'compare verify ack');
    expect(verify.requestId, requestId);
    expect(verify.codeHash, pairingCodeHash(code, requestId));

    final connectedCompleter = Completer<void>();
    client.onConnected = (_) {
      if (!connectedCompleter.isCompleted) connectedCompleter.complete();
    };
    mobile.send(
      const ConnectFinalPacket(requestId, true),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: client.port,
    );
    await _must(connectedCompleter.future, 'compare session established');
    expect(client.isConnected, isTrue);
    expect(client.isVerifying, isFalse);
  });

  test(
    'config handshake adopts the feeder rate and ignores foreign tokens',
    () async {
      final client = await Client.create(port: 0, deviceName: 'Test PC');
      addTearDown(client.dispose);
      final mobile = await _startMobile();

      final ackCompleter = Completer<ConfigAckPacket>();
      mobile.listen((buffer) {
        final p = buffer.packet;
        if (p is ConfigAckPacket && !ackCompleter.isCompleted) {
          ackCompleter.complete(p);
        }
      });

      const sessionToken = 0xC0FFEE;
      await _pair(client, mobile, sessionToken: sessionToken);
      expect(client.feederRateHz, 60);

      // Foreign-token config is ignored: no ack, rate unchanged.
      mobile.send(
        ConfigPacket(999999, 1, 120),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      await Future.delayed(const Duration(milliseconds: 300));
      expect(ackCompleter.isCompleted, isFalse);
      expect(client.feederRateHz, 60);

      // Session config is acked and adopted.
      mobile.send(
        ConfigPacket(sessionToken, 2, 120),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: client.port,
      );
      final ack = await _must(ackCompleter.future, 'config ack');
      expect(ack.requestId, 2);
      expect(ack.rateHz, 120);
      expect(ack.accepted, isTrue);
      expect(client.feederRateHz, 120);
    },
  );

  test('silence past the heartbeat timeout ends the session', () async {
    final client = await Client.create(
      port: 0,
      deviceName: 'Test PC',
      config: const ClientConfig(
        heartbeatTimeout: Duration(milliseconds: 300),
        watchdogInterval: Duration(milliseconds: 50),
      ),
    );
    addTearDown(client.dispose);
    final mobile = await _startMobile();

    await _pair(client, mobile);

    final dropped = Completer<SessionEndReason>();
    client.onDisconnected = dropped.complete;

    expect(
      await _must(dropped.future, 'watchdog timeout'),
      SessionEndReason.timeout,
    );
    expect(client.isConnected, isFalse);
  });
}
