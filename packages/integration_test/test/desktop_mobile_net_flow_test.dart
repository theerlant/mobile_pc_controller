import 'dart:async';
import 'dart:io';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/src/generic_state.dart';
import 'package:core/controller_state/src/xinput_state.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:desktop_client/services/client.dart';
import 'package:desktop_client/services/controller_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/services/server.dart' hide SessionEndReason;

/// End-to-end flow tests over real UDP loopback sockets with the real
/// [Client] (desktop) and [Server] (mobile) classes.
///
/// Covers: broadcast discovery (+ stale prune), pairing-code connect accept /
/// deny / wrong-code rejection / timeout, deliberate id-conflict refresh,
/// data streaming at 60/90/120 Hz, heartbeat keepalive (+ watchdog death on
/// silence), and disconnect in both directions (fire-and-forget, no ack).
///
/// NOTE on rates: the test paces `hz` packets 1/hz apart and asserts delivery
/// ratio + ordering. It proves the sequence/throughput path at those packet
/// counts on loopback; it cannot prove real-world Wi-Fi will sustain 120 Hz.

/// Distinct state per index: the `buttons` field is the exact marker, so no
/// float round-trip ambiguity when asserting order/content.
ControllerState _stateFor(int i) => ControllerState(
  genericState: GenericInputState(
    x: 0,
    y: 0,
    z: 0,
    rx: 0,
    ry: 0,
    rz: 0,
    buttons: i,
    dpad: -1,
  ),
  xinputState: XInputState.neutral,
);

/// Throws [TimeoutException] when [future] does not complete in time.
Future<T> _must<T>(Future<T> future, String what) => future.timeout(
  const Duration(seconds: 5),
  onTimeout: () => throw TimeoutException('timed out waiting for $what'),
);

/// Creates a directly-connected pair (loopback, no broadcast round-trip).
/// The client auto-verifies with the real pairing code unless [accept] is
/// false (then it denies).
Future<(Client, Server)> _connectedPair({
  required bool accept,
  ServerConfig config = const ServerConfig(),
}) async {
  final client = await Client.create(
    port: 0,
    deviceId: 111,
    deviceName: 'test-pc',
  );
  final server = await Server.create(
    port: 0,
    deviceId: 222,
    deviceName: 'test-phone',
    config: config,
  );
  try {
    client.onPendingConnection = (_) {
      if (accept) {
        client.verifyCode(server.pendingPairingCode!);
      } else {
        client.denyPendingConnection();
      }
    };
    final serverDone = Completer<void>();
    final clientDone = Completer<void>();
    server.onConnected = (_) => serverDone.complete();
    client.onConnected = (_) => clientDone.complete();
    server.onConnectionDenied = () =>
        serverDone.completeError(StateError('denied'));

    expect(
      server.connect(
        address: InternetAddress.loopbackIPv4,
        port: client.port,
        targetDeviceId: client.deviceId,
        targetDeviceName: client.deviceName,
      ),
      isTrue,
    );

    if (accept) {
      await _must(
        Future.wait([serverDone.future, clientDone.future]),
        'connect handshake',
      );
      expect(server.isConnected, isTrue);
      expect(client.isConnected, isTrue);
      expect(
        server.connectedPeer!.sessionToken,
        client.connectedPeer!.sessionToken,
      );
    } else {
      await expectLater(serverDone.future, throwsStateError);
      expect(server.isConnected, isFalse);
      expect(client.isConnected, isFalse);
    }
    return (client, server);
  } catch (_) {
    client.dispose();
    server.dispose();
    rethrow;
  }
}

void main() {
  group('broadcast discovery', () {
    test(
      'server discovers client broadcast and prunes it when stale',
      () async {
        final client = await Client.create(
          port: 0,
          deviceId: 111,
          deviceName: 'test-pc',
          config: const ClientConfig(
            broadcastInterval: Duration(milliseconds: 200),
          ),
        );
        final server = await Server.create(
          port: 0,
          deviceId: 222,
          config: const ServerConfig(discoveryTimeout: Duration(seconds: 1)),
        );
        try {
          final found = Completer<DiscoveredPeer>();
          server.onDiscovered = (peer) {
            if (!found.isCompleted) found.complete(peer);
          };
          // Repeat: broadcast is UDP, one datagram may drop even on loopback.
          client.startBroadcasting(targetPort: server.port);

          final peer = await _must(found.future, 'broadcast discovery');
          expect(peer.deviceId, client.deviceId);
          expect(peer.deviceName, client.deviceName);
          expect(server.peerById(client.deviceId), isNotNull);

          // Stale prune: stop broadcasts, entry must expire -> onLost.
          final lost = Completer<int>();
          server.onLost = lost.complete;
          client.stopBroadcasting();
          expect(await _must(lost.future, 'stale prune'), client.deviceId);
          expect(server.peerById(client.deviceId), isNull);
        } finally {
          client.dispose();
          server.dispose();
        }
      },
    );
  });

  group('connect establishment', () {
    test('accept completes the handshake with matching sessionToken', () async {
      final (client, server) = await _connectedPair(accept: true);
      try {
        expect(server.pendingPeer, isNull);
        expect(client.pendingRequest, isNull);
      } finally {
        client.dispose();
        server.dispose();
      }
    });

    test('deny fails the handshake without a session', () async {
      final (client, server) = await _connectedPair(accept: false);
      try {
        expect(server.pendingPeer, isNull);
      } finally {
        client.dispose();
        server.dispose();
      }
    });

    test('wrong codes exhaust the attempt budget without a session', () async {
      final client = await Client.create(
        port: 0,
        deviceId: 111,
        deviceName: 'test-pc',
      );
      final server = await Server.create(
        port: 0,
        deviceId: 222,
        deviceName: 'test-phone',
      );
      try {
        final pending = Completer<void>();
        client.onPendingConnection = (_) {
          if (!pending.isCompleted) pending.complete();
        };
        expect(
          server.connect(
            address: InternetAddress.loopbackIPv4,
            port: client.port,
            targetDeviceId: client.deviceId,
            targetDeviceName: client.deviceName,
          ),
          isTrue,
        );
        await _must(pending.future, 'pending request');
        expect(server.pendingPairingCode, matches(RegExp(r'^\d{6}$')));

        // Deterministically wrong: flip the first digit of the real code.
        final real = server.pendingPairingCode!;
        final wrong = '${real[0] == '0' ? '1' : '0'}${real.substring(1)}';

        final serverFailed = Completer<void>();
        final clientRejected = Completer<void>();
        server.onVerificationFailed = () {
          if (!serverFailed.isCompleted) serverFailed.complete();
        };
        client.onCodeRejected = () {
          if (!clientRejected.isCompleted) clientRejected.complete();
        };
        for (var i = 0; i < 3; i++) {
          expect(client.verifyCode(wrong), isTrue);
          await Future.delayed(const Duration(milliseconds: 200));
        }
        await _must(serverFailed.future, 'verification failure');
        await _must(clientRejected.future, 'code rejection');
        expect(server.isConnected, isFalse);
        expect(client.isConnected, isFalse);
        expect(server.hasPendingConnection, isFalse);
        expect(client.pendingRequest, isNull);
      } finally {
        client.dispose();
        server.dispose();
      }
    });

    test('no listener -> ack timeout fires', () async {
      final server = await Server.create(
        port: 0,
        config: const ServerConfig(ackTimeout: Duration(milliseconds: 500)),
      );
      try {
        // Grab a port then close it so nothing answers the request.
        final squat = await UdpSocket.create(0);
        final deadPort = squat.port;
        squat.dispose();

        final timedOut = Completer<void>();
        server.onConnectTimeout = timedOut.complete;
        expect(
          server.connect(
            address: InternetAddress.loopbackIPv4,
            port: deadPort,
            targetDeviceId: 999,
          ),
          isTrue,
        );
        await _must(timedOut.future, 'ack timeout');
        expect(server.hasPendingConnection, isFalse);
        expect(server.isConnected, isFalse);
      } finally {
        server.dispose();
      }
    });
  });

  group('id conflict', () {
    test('deliberate refresh regenerates both device ids', () async {
      final client = await Client.create(port: 0, deviceId: 111);
      final server = await Server.create(port: 0, deviceId: 222);
      final probe = await UdpSocket.create(0);
      try {
        final clientRegen = Completer<int>();
        final serverRegen = Completer<int>();
        client.onIdRegenerated = clientRegen.complete;
        server.onIdRegenerated = serverRegen.complete;

        expect(
          probe.send(
            IdConflictPacket(client.deviceId),
            targetAddress: InternetAddress.loopbackIPv4,
            targetPort: client.port,
          ),
          isTrue,
        );
        expect(
          probe.send(
            IdConflictPacket(server.deviceId),
            targetAddress: InternetAddress.loopbackIPv4,
            targetPort: server.port,
          ),
          isTrue,
        );

        final newClientId = await _must(clientRegen.future, 'client id regen');
        final newServerId = await _must(serverRegen.future, 'server id regen');
        expect(newClientId, isNot(111));
        expect(newServerId, isNot(222));
        expect(client.deviceId, newClientId);
        expect(server.deviceId, newServerId);
      } finally {
        probe.dispose();
        client.dispose();
        server.dispose();
      }
    });
  });

  group('data streaming', () {
    for (final hz in [60, 90, 120]) {
      test('sustains ${hz}Hz with order preserved', () async {
        final (client, server) = await _connectedPair(
          accept: true,
          config: ServerConfig(rateHz: hz),
        );
        try {
          const count = 120; // fixed sample; pacing follows hz below
          final seen = <int>[];
          ControllerState? lastState;
          client.onState = (state) {
            seen.add(state.genericState.buttons);
            lastState = state;
          };

          final period = Duration(microseconds: 1000000 ~/ hz);
          for (var i = 0; i < count; i++) {
            expect(server.sendState(_stateFor(i)), isTrue);
            await Future.delayed(period);
          }
          await Future.delayed(const Duration(milliseconds: 500));

          // Delivery ratio: loopback should be near-lossless; allow 20%.
          expect(seen.length, greaterThanOrEqualTo((count * 0.8).floor()));

          // Order: strictly increasing markers, no dupes/replays.
          for (var k = 1; k < seen.length; k++) {
            expect(seen[k], greaterThan(seen[k - 1]));
          }

          // Channel still healthy afterwards: marker state round-trips whole.
          const marker = 0x7FFFFFFF;
          final expected = _stateFor(marker);
          var applied = false;
          for (var attempt = 0; attempt < 20 && !applied; attempt++) {
            server.sendState(expected);
            await Future.delayed(const Duration(milliseconds: 100));
            // NB: GenericInputState/XInputState don't define ==, so compare
            // the wire bytes instead of the objects.
            applied =
                lastState?.toBytes().toString() ==
                expected.toBytes().toString();
          }
          expect(applied, isTrue);
        } finally {
          client.dispose();
          server.dispose();
        }
      });
    }
  });

  group('heartbeat liveness', () {
    test(
      'automatic heartbeats hold the session; silence triggers the watchdog',
      () async {
        final client = await Client.create(
          port: 0,
          deviceId: 111,
          config: const ClientConfig(heartbeatTimeout: Duration(seconds: 1)),
        );
        final server = await Server.create(
          port: 0,
          deviceId: 222,
          config: const ServerConfig(
            heartbeatInterval: Duration(milliseconds: 100),
          ),
        );
        try {
          final (connectedClient, connectedServer) = await _connectedPairHack(
            client,
            server,
          );
          expect(connectedClient, isTrue);
          expect(connectedServer, isTrue);

          // Probes alone (no data) keep the desktop watchdog fed.
          var dropped = false;
          client.onDisconnected = (_) => dropped = true;
          await Future.delayed(const Duration(milliseconds: 1500));
          expect(dropped, isFalse);
          expect(client.isConnected, isTrue);

          // Closing the mobile side stops the probes; the desktop drops it.
          final dead = Completer<SessionEndReason>();
          client.onDisconnected = (reason) {
            if (!dead.isCompleted) dead.complete(reason);
          };
          server.dispose();
          expect(
            await _must(dead.future, 'watchdog timeout'),
            SessionEndReason.timeout,
          );
          expect(client.isConnected, isFalse);
        } finally {
          client.dispose();
          server.dispose();
        }
      },
    );
  });

  group('disconnect', () {
    test('server disconnect reaches client without ack', () async {
      final (client, server) = await _connectedPair(accept: true);
      final controller = ControllerService(client)..start();
      try {
        final applied = Completer<void>();
        controller.onState = (_) {
          if (!applied.isCompleted) applied.complete();
        };
        expect(server.sendState(_stateFor(42)), isTrue);
        await _must(applied.future, 'controller state');

        final dead = Completer<void>();
        client.onDisconnected = (_) {
          if (!dead.isCompleted) dead.complete();
        };
        expect(server.disconnect(), isTrue);
        await _must(dead.future, 'server-initiated disconnect');
        expect(client.isConnected, isFalse);
        expect(server.isConnected, isFalse);
        // Receiver resets to neutral input on drop (compared by bytes:
        // the sub-states don't define ==).
        expect(
          controller.state.state.toBytes().toString(),
          ControllerState.neutral.toBytes().toString(),
        );
      } finally {
        controller.dispose();
        client.dispose();
        server.dispose();
      }
    });

    test('client disconnect reaches server without ack', () async {
      final (client, server) = await _connectedPair(accept: true);
      try {
        final dead = Completer<void>();
        server.onDisconnected = (_) => dead.complete();
        expect(client.disconnect(), isTrue);
        await _must(dead.future, 'client-initiated disconnect');
        expect(server.isConnected, isFalse);
        expect(client.isConnected, isFalse);
      } finally {
        client.dispose();
        server.dispose();
      }
    });

    test(
      'client and server fall back to next free port and discover/pair cleanly',
      () async {
        final dummyDesktop = await UdpSocket.create(0);
        final dummyMobile = await UdpSocket.create(0);
        final client = await Client.create(
          fallbackPorts: [dummyDesktop.port, 0],
          deviceId: 1234,
          deviceName: 'fallback-pc',
        );
        final server = await Server.create(
          fallbackPorts: [dummyMobile.port, 0],
          deviceId: 5678,
          deviceName: 'fallback-phone',
        );
        try {
          expect(client.port, isNot(dummyDesktop.port));
          expect(server.port, isNot(dummyMobile.port));

          final found = Completer<DiscoveredPeer>();
          server.onDiscovered = (peer) {
            if (!found.isCompleted) found.complete(peer);
          };
          client.startBroadcasting(targetPorts: [dummyMobile.port, server.port]);

          final peer = await _must(found.future, 'fallback discovery');
          expect(peer.deviceId, client.deviceId);
          expect(peer.port, client.port);

          client.onPendingConnection = (_) =>
              client.verifyCode(server.pendingPairingCode!);
          final serverConnected = Completer<void>();
          final clientConnected = Completer<void>();
          server.onConnected = (_) => serverConnected.complete();
          client.onConnected = (_) => clientConnected.complete();

          expect(server.connectToDiscovered(peer.deviceId), isTrue);
          await _must(
            Future.wait([serverConnected.future, clientConnected.future]),
            'fallback connect',
          );

          expect(client.isConnected, isTrue);
          expect(server.isConnected, isTrue);
        } finally {
          client.dispose();
          server.dispose();
          dummyDesktop.dispose();
          dummyMobile.dispose();
        }
      },
    );
  });
}

/// Connects an already-created [client]/[server] pair over loopback with
/// auto-verify. Returns (clientConnected, serverConnected).
Future<(bool, bool)> _connectedPairHack(Client client, Server server) async {
  client.onPendingConnection = (_) =>
      client.verifyCode(server.pendingPairingCode!);
  final serverDone = Completer<void>();
  final clientDone = Completer<void>();
  server.onConnected = (_) => serverDone.complete();
  client.onConnected = (_) => clientDone.complete();
  server.connect(
    address: InternetAddress.loopbackIPv4,
    port: client.port,
    targetDeviceId: client.deviceId,
    targetDeviceName: client.deviceName,
  );
  await _must(
    Future.wait([serverDone.future, clientDone.future]),
    'connect handshake',
  );
  return (client.isConnected, server.isConnected);
}
