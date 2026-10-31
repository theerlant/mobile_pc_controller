import 'dart:async';
import 'dart:io';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/config_packets.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/network_packet/packets/ping_packets.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:core/utils/pairing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/services/server.dart';

Future<T> _must<T>(Future<T> future, String what) => future.timeout(
  const Duration(seconds: 5),
  onTimeout: () => throw TimeoutException('timed out waiting for $what'),
);

Future<void> _outcomeOf(Server server, PairingOutcome expected) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (server.lastOutcome != expected) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('timed out waiting for outcome $expected');
    }
    await Future.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  test(
    'Plan-C connect sends decodable code and completes on valid proof',
    () async {
      final server = await Server.create(
        port: 0,
        deviceName: 'Test Phone',
        config: const ServerConfig(ackTimeout: Duration(seconds: 30)),
      );
      addTearDown(server.dispose);

      final desktop = await UdpSocket.create(0);
      addTearDown(desktop.dispose);
      final requestCompleter = Completer<ConnectRequestPacket>();
      desktop.listen((buffer) {
        final packet = buffer.packet;
        if (packet is ConnectRequestPacket && !requestCompleter.isCompleted) {
          requestCompleter.complete(packet);
        }
      });

      expect(
        server.connect(
          address: InternetAddress.loopbackIPv4,
          port: desktop.port,
          targetDeviceId: 999,
          targetDeviceName: 'Test PC',
        ),
        isTrue,
      );
      expect(server.hasPendingConnection, isTrue);
      final code = server.pendingPairingCode;
      expect(code, isNotNull);
      expect(isValidPairingCodeFormat(code!), isTrue);

      final request = await _must(requestCompleter.future, 'connect request');
      expect(request.targetId, 999);
      expect(request.compareCode, code);

      final connectedCompleter = Completer<void>();
      server.onConnected = (_) {
        if (!connectedCompleter.isCompleted) connectedCompleter.complete();
      };
      desktop.send(
        ConnectAcknowledgePacket.verify(
          requestId: request.requestId,
          codeHash: pairingCodeHash(code, request.requestId),
        ),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: server.port,
      );
      await _must(connectedCompleter.future, 'session established');
      expect(server.isConnected, isTrue);
      expect(server.hasPendingConnection, isFalse);
      expect(server.connectedPeer?.deviceName, 'Test PC');
      expect(server.lastOutcome, PairingOutcome.connected);

      expect(server.disconnect(), isTrue);
      expect(server.isConnected, isFalse);
    },
  );

  test('manual connect uses the wildcard target and pairs', () async {
    final server = await Server.create(port: 0, deviceName: 'Test Phone');
    addTearDown(server.dispose);

    final desktop = await UdpSocket.create(0);
    addTearDown(desktop.dispose);
    final requestCompleter = Completer<ConnectRequestPacket>();
    desktop.listen((buffer) {
      final packet = buffer.packet;
      if (packet is ConnectRequestPacket && !requestCompleter.isCompleted) {
        requestCompleter.complete(packet);
      }
    });

    final result = await server.connectManual(
      host: '127.0.0.1',
      port: desktop.port,
    );
    expect(result, ManualConnectResult.started);

    final request = await _must(requestCompleter.future, 'connect request');
    expect(request.targetId, 0);
    expect(server.pendingTarget?.isManual, isTrue);
    expect(server.pendingExpiresAt, isNotNull);

    final connectedCompleter = Completer<void>();
    server.onConnected = (_) {
      if (!connectedCompleter.isCompleted) connectedCompleter.complete();
    };
    desktop.send(
      ConnectAcknowledgePacket.verify(
        requestId: request.requestId,
        codeHash: pairingCodeHash(
          server.pendingPairingCode!,
          request.requestId,
        ),
      ),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: server.port,
    );
    await _must(connectedCompleter.future, 'session established');
    expect(server.isConnected, isTrue);
    expect(server.connectedPeer?.deviceId, 0);
  });

  test('desktop deny surfaces onConnectionDenied', () async {
    final server = await Server.create(port: 0, deviceName: 'Test Phone');
    addTearDown(server.dispose);
    final desktop = await UdpSocket.create(0);
    addTearDown(desktop.dispose);

    final requestCompleter = Completer<ConnectRequestPacket>();
    desktop.listen((buffer) {
      final packet = buffer.packet;
      if (packet is ConnectRequestPacket && !requestCompleter.isCompleted) {
        requestCompleter.complete(packet);
      }
    });

    expect(
      server.connect(
        address: InternetAddress.loopbackIPv4,
        port: desktop.port,
        targetDeviceId: 999,
      ),
      isTrue,
    );
    final request = await _must(requestCompleter.future, 'connect request');

    final deniedCompleter = Completer<void>();
    server.onConnectionDenied = () {
      if (!deniedCompleter.isCompleted) deniedCompleter.complete();
    };
    desktop.send(
      ConnectAcknowledgePacket.deny(request.requestId),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: server.port,
    );
    await _must(deniedCompleter.future, 'deny');
    expect(server.hasPendingConnection, isFalse);
    expect(server.isConnected, isFalse);
    expect(server.lastOutcome, PairingOutcome.denied);
  });

  test('pairing outcome reports how each handshake ended', () async {
    final server = await Server.create(
      port: 0,
      deviceName: 'Test Phone',
      config: const ServerConfig(
        ackTimeout: Duration(milliseconds: 300),
        maxVerifyAttempts: 1,
      ),
    );
    addTearDown(server.dispose);

    final desktop = await UdpSocket.create(0);
    addTearDown(desktop.dispose);

    final requests = <ConnectRequestPacket>[];
    desktop.listen((buffer) {
      final packet = buffer.packet;
      if (packet is ConnectRequestPacket) requests.add(packet);
    });

    Future<ConnectRequestPacket> nextRequest() async {
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (requests.isEmpty) {
        if (DateTime.now().isAfter(deadline)) {
          throw TimeoutException('timed out waiting for connect request');
        }
        await Future.delayed(const Duration(milliseconds: 10));
      }
      return requests.removeAt(0);
    }

    bool connect() => server.connect(
      address: InternetAddress.loopbackIPv4,
      port: desktop.port,
      targetDeviceId: 999,
    );

    expect(server.lastOutcome, PairingOutcome.none);

    expect(connect(), isTrue);
    await nextRequest();
    expect(server.hasPendingConnection, isTrue);
    expect(server.cancelPendingConnection(), isTrue);
    expect(server.hasPendingConnection, isFalse);
    expect(server.lastOutcome, PairingOutcome.cancelled);

    expect(connect(), isTrue);
    final denied = await nextRequest();
    desktop.send(
      ConnectAcknowledgePacket.deny(denied.requestId),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: server.port,
    );
    await _must(_outcomeOf(server, PairingOutcome.denied), 'deny');
    expect(server.hasPendingConnection, isFalse);

    expect(connect(), isTrue);
    final mismatched = await nextRequest();
    desktop.send(
      ConnectAcknowledgePacket.verify(
        requestId: mismatched.requestId,
        codeHash: pairingCodeHash('000000', mismatched.requestId),
      ),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: server.port,
    );
    await _must(
      _outcomeOf(server, PairingOutcome.verificationFailed),
      'code mismatch',
    );

    expect(connect(), isTrue);
    await nextRequest();
    await _must(_outcomeOf(server, PairingOutcome.timeout), 'timeout');
    expect(server.hasPendingConnection, isFalse);
  });

  test('remote disconnect mid-handshake clears pending silently', () async {
    final server = await Server.create(port: 0, deviceName: 'Test Phone');
    addTearDown(server.dispose);
    final desktop = await UdpSocket.create(0);
    addTearDown(desktop.dispose);

    final requestCompleter = Completer<ConnectRequestPacket>();
    desktop.listen((buffer) {
      final packet = buffer.packet;
      if (packet is ConnectRequestPacket && !requestCompleter.isCompleted) {
        requestCompleter.complete(packet);
      }
    });

    expect(
      server.connect(
        address: InternetAddress.loopbackIPv4,
        port: desktop.port,
        targetDeviceId: 999,
      ),
      isTrue,
    );
    final request = await _must(requestCompleter.future, 'connect request');

    desktop.send(
      DisconnectPacket(request.sessionToken),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: server.port,
    );
    await Future.delayed(const Duration(milliseconds: 300));
    expect(server.hasPendingConnection, isFalse);
  });

  test(
    'broadcasts refresh discovered peers and stale ones are removed',
    () async {
      final server = await Server.create(
        port: 0,
        deviceName: 'Test Phone',
        config: const ServerConfig(
          discoveryTimeout: Duration(milliseconds: 150),
          discoverySweepInterval: Duration(milliseconds: 50),
        ),
      );
      addTearDown(server.dispose);

      final probe = await UdpSocket.create(0);
      addTearDown(probe.dispose);

      final discovered = Completer<DiscoveredPeer>();
      server.onDiscovered = (peer) {
        if (!discovered.isCompleted) discovered.complete(peer);
      };
      probe.send(
        const BroadcastPacket(999, 'Test PC'),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: server.port,
      );

      final peer = await _must(discovered.future, 'broadcast discovery');
      expect(peer.deviceId, 999);
      expect(server.peerById(999)?.deviceName, 'Test PC');

      final lost = Completer<int>();
      server.onLost = lost.complete;
      expect(await _must(lost.future, 'stale prune'), 999);
      expect(server.peerById(999), isNull);
    },
  );

  test(
    'id collision asks the sender to refresh and regenerates locally',
    () async {
      final server = await Server.create(
        port: 0,
        deviceId: 222,
        deviceName: 'Test Phone',
      );
      addTearDown(server.dispose);

      final probe = await UdpSocket.create(0);
      addTearDown(probe.dispose);

      final conflict = Completer<IdConflictPacket>();
      probe.listen((buffer) {
        final packet = buffer.packet;
        if (packet is IdConflictPacket && !conflict.isCompleted) {
          conflict.complete(packet);
        }
      });

      probe.send(
        const BroadcastPacket(222, 'Same id'),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: server.port,
      );

      final packet = await _must(conflict.future, 'id conflict');
      expect(packet.deviceId, 222);
      expect(server.deviceId, isNot(222));
      expect(server.peerById(222), isNull);
    },
  );

  test('silence past the connection timeout ends the session', () async {
    final server = await Server.create(
      port: 0,
      deviceName: 'Test Phone',
      config: const ServerConfig(
        heartbeatInterval: Duration(milliseconds: 50),
        connectionTimeout: Duration(milliseconds: 300),
      ),
    );
    addTearDown(server.dispose);

    final desktop = await UdpSocket.create(0);
    addTearDown(desktop.dispose);

    var replyToPings = true;
    final requestCompleter = Completer<ConnectRequestPacket>();
    desktop.listen((buffer) {
      final packet = buffer.packet;
      if (packet is ConnectRequestPacket && !requestCompleter.isCompleted) {
        requestCompleter.complete(packet);
      } else if (packet is PingPacket && replyToPings) {
        desktop.send(
          PongPacket(
            packet.sessionToken,
            packet.pingId,
            packet.tSendUs,
            DateTime.now().microsecondsSinceEpoch,
          ),
          targetAddress: InternetAddress.loopbackIPv4,
          targetPort: server.port,
        );
      }
    });

    final connectedCompleter = Completer<void>();
    server.onConnected = (_) {
      if (!connectedCompleter.isCompleted) connectedCompleter.complete();
    };
    expect(
      server.connect(
        address: InternetAddress.loopbackIPv4,
        port: desktop.port,
        targetDeviceId: 999,
      ),
      isTrue,
    );
    final request = await _must(requestCompleter.future, 'connect request');
    desktop.send(
      ConnectAcknowledgePacket.verify(
        requestId: request.requestId,
        codeHash: pairingCodeHash(
          server.pendingPairingCode!,
          request.requestId,
        ),
      ),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: server.port,
    );
    await _must(connectedCompleter.future, 'session established');

    await Future.delayed(const Duration(milliseconds: 200));
    expect(server.isConnected, isTrue);

    final dropped = Completer<SessionEndReason>();
    server.onDisconnected = (reason) => dropped.complete(reason);
    replyToPings = false;

    expect(
      await _must(dropped.future, 'connection timeout'),
      SessionEndReason.timeout,
    );
    expect(server.isConnected, isFalse);
  });

  test(
    'setRateHz negotiates, throttles sends, and rejects bad rates',
    () async {
      final server = await Server.create(port: 0, deviceName: 'Test Phone');
      addTearDown(server.dispose);
      final desktop = await UdpSocket.create(0);
      addTearDown(desktop.dispose);

      expect(server.setRateHz(240), isFalse);
      expect(server.setRateHz(120), isFalse);

      final requestCompleter = Completer<ConnectRequestPacket>();
      final configCompleter = Completer<ConfigPacket>();
      desktop.listen((buffer) {
        final packet = buffer.packet;
        if (packet is ConnectRequestPacket && !requestCompleter.isCompleted) {
          requestCompleter.complete(packet);
        } else if (packet is ConfigPacket && !configCompleter.isCompleted) {
          configCompleter.complete(packet);
        } else if (packet is PingPacket) {
          desktop.send(
            PongPacket(
              packet.sessionToken,
              packet.pingId,
              packet.tSendUs,
              DateTime.now().microsecondsSinceEpoch,
            ),
            targetAddress: InternetAddress.loopbackIPv4,
            targetPort: server.port,
          );
        }
      });

      expect(
        server.connect(
          address: InternetAddress.loopbackIPv4,
          port: desktop.port,
          targetDeviceId: 999,
        ),
        isTrue,
      );
      final request = await _must(requestCompleter.future, 'connect request');
      final connectedCompleter = Completer<void>();
      server.onConnected = (_) {
        if (!connectedCompleter.isCompleted) connectedCompleter.complete();
      };
      desktop.send(
        ConnectAcknowledgePacket.verify(
          requestId: request.requestId,
          codeHash: pairingCodeHash(
            server.pendingPairingCode!,
            request.requestId,
          ),
        ),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: server.port,
      );
      await _must(connectedCompleter.future, 'session established');
      expect(server.rateHz, 60);

      expect(server.sendState(ControllerState.neutral), isTrue);
      expect(server.sendState(ControllerState.neutral), isFalse);

      final rateCompleter = Completer<int>();
      server.onRateChanged = (rate) {
        if (!rateCompleter.isCompleted) rateCompleter.complete(rate);
      };
      expect(server.setRateHz(120), isTrue);
      expect(server.hasPendingConfig, isTrue);
      expect(server.setRateHz(90), isFalse);

      final config = await _must(configCompleter.future, 'config proposal');
      expect(config.sessionToken, request.sessionToken);
      expect(config.rateHz, 120);
      desktop.send(
        ConfigAckPacket(config.requestId, config.rateHz, true),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: server.port,
      );
      expect(await _must(rateCompleter.future, 'rate confirmed'), 120);
      expect(server.rateHz, 120);
      expect(server.hasPendingConfig, isFalse);
    },
  );
}
