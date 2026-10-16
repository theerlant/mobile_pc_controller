import 'dart:async';
import 'dart:io';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/network_packet/packet_resolver.dart';
import 'package:core/network_packet/packets/config_packets.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/ping_packets.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:core/utils/pairing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/services/server/server.dart';

Future<T> _must<T>(Future<T> future, String what) => future.timeout(
  const Duration(seconds: 5),
  onTimeout: () => throw TimeoutException('timed out waiting for $what'),
);

void main() {
  test('Plan-C connect sends decodable code and completes on valid proof',
      () async {
    final server = await Server.create(
      port: 0,
      deviceName: 'Test Phone',
      ackTimeout: const Duration(seconds: 30),
    );
    addTearDown(server.dispose);

    // Fake desktop side.
    final desktop = await UdpSocket.create(0);
    addTearDown(desktop.dispose);
    final requestCompleter = Completer<ConnectRequestPacket>();
    desktop.listen((buffer) {
      final p = buffer.packet;
      if (p is ConnectRequestPacket && !requestCompleter.isCompleted) {
        requestCompleter.complete(p);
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

    // The request on the wire decodes (via the shared resolver) to the
    // same code the phone screen shows: what the PC will display.
    final request = await _must(requestCompleter.future, 'connect request');
    expect(request.targetId, 999);
    final resolved = resolveNetworkPacket(request.toBuffer());
    expect(resolved, isA<ConnectRequestPacket>());
    expect((resolved as ConnectRequestPacket).compareCode, code);

    // Desktop taps Match: same hash proof the mobile verifies.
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
    // The mobile answers Final(accept) and connects. (The Final goes to
    // the desktop socket; the server's own state is what we assert.)
    await _must(connectedCompleter.future, 'session established');
    expect(server.isConnected, isTrue);
    expect(server.hasPendingConnection, isFalse);
    expect(server.connectedPeer?.deviceName, 'Test PC');

    // Disconnect tears down locally.
    expect(server.disconnect(), isTrue);
    expect(server.isConnected, isFalse);
  });

  test('desktop deny surfaces onConnectionDenied', () async {
    final server = await Server.create(port: 0, deviceName: 'Test Phone');
    addTearDown(server.dispose);
    final desktop = await UdpSocket.create(0);
    addTearDown(desktop.dispose);

    final requestCompleter = Completer<ConnectRequestPacket>();
    desktop.listen((buffer) {
      final p = buffer.packet;
      if (p is ConnectRequestPacket && !requestCompleter.isCompleted) {
        requestCompleter.complete(p);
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
  });

  test('remote disconnect mid-handshake clears pending silently', () async {
    final server = await Server.create(port: 0, deviceName: 'Test Phone');
    addTearDown(server.dispose);
    final desktop = await UdpSocket.create(0);
    addTearDown(desktop.dispose);

    final requestCompleter = Completer<ConnectRequestPacket>();
    desktop.listen((buffer) {
      final p = buffer.packet;
      if (p is ConnectRequestPacket && !requestCompleter.isCompleted) {
        requestCompleter.complete(p);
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

    // Desktop walks away mid-handshake (mirrors deny-then-dropped-verify).
    desktop.send(
      DisconnectPacket(request.sessionToken),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: server.port,
    );
    await Future.delayed(const Duration(milliseconds: 300));
    expect(server.hasPendingConnection, isFalse);
  });

  test('ping probe measures round-trip and ignores foreign pongs', () async {
    final server = await Server.create(port: 0, deviceName: 'Test Phone');
    addTearDown(server.dispose);
    final desktop = await UdpSocket.create(0);
    addTearDown(desktop.dispose);

    // Fake desktop with a skewed clock (+80ms): the mobile must learn the
    // offset from the exchange and share it back in subsequent pings.
    const skewUs = 80000;
    final pingOffsets = <int>[];
    final requestCompleter = Completer<ConnectRequestPacket>();
    desktop.listen((buffer) {
      final p = buffer.packet;
      if (p is ConnectRequestPacket && !requestCompleter.isCompleted) {
        requestCompleter.complete(p);
      } else if (p is PingPacket) {
        pingOffsets.add(p.clockOffsetUs);
        desktop.send(
          PongPacket(
            p.sessionToken,
            p.pingId,
            p.tSendUs,
            DateTime.now().microsecondsSinceEpoch + skewUs,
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
        codeHash: pairingCodeHash(server.pendingPairingCode!, request.requestId),
      ),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: server.port,
    );
    await _must(connectedCompleter.future, 'session established');

    final latencyCompleter = Completer<int>();
    server.onLatency = (rtt) {
      if (!latencyCompleter.isCompleted) latencyCompleter.complete(rtt);
    };
    server.startPing(pingInterval: const Duration(milliseconds: 50));
    final rtt = await _must(latencyCompleter.future, 'first pong');
    expect(rtt, greaterThanOrEqualTo(0));
    expect(rtt, lessThan(1000000));
    expect(server.lastRttUs, rtt);
    expect(server.lastOneWayUs, rtt ~/ 2);

    // The next probe shares the learned offset (~+80ms skew) back, which is
    // what lets the desktop display the same one-way leg.
    await _must(
      Future.doWhile(() async {
        await Future.delayed(const Duration(milliseconds: 20));
        return pingOffsets.length < 2;
      }),
      'second probe with offset',
    );
    expect(pingOffsets[0], 0);
    expect(pingOffsets.last, greaterThan(skewUs - 20000));
    expect(pingOffsets.last, lessThan(skewUs + 20000));
    server.stopPing();

    // Foreign-token pong is ignored: let any in-flight pong settle, then
    // the value must not move.
    await Future.delayed(const Duration(milliseconds: 300));
    final settled = server.lastRttUs;
    desktop.send(
      const PongPacket(1, 0, 0, 0),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: server.port,
    );
    await Future.delayed(const Duration(milliseconds: 200));
    expect(server.lastRttUs, settled);
  });

  test('setRateHz negotiates, throttles sends, and rejects bad rates',
      () async {
    final server = await Server.create(port: 0, deviceName: 'Test Phone');
    addTearDown(server.dispose);
    final desktop = await UdpSocket.create(0);
    addTearDown(desktop.dispose);

    // Unsupported rates never hit the wire.
    expect(server.setRateHz(240), isFalse);
    // Nothing to negotiate while disconnected.
    expect(server.setRateHz(120), isFalse);

    final requestCompleter = Completer<ConnectRequestPacket>();
    final configCompleter = Completer<ConfigPacket>();
    desktop.listen((buffer) {
      final p = buffer.packet;
      if (p is ConnectRequestPacket && !requestCompleter.isCompleted) {
        requestCompleter.complete(p);
      } else if (p is ConfigPacket && !configCompleter.isCompleted) {
        configCompleter.complete(p);
      } else if (p is PingPacket) {
        desktop.send(
          PongPacket(
            p.sessionToken,
            p.pingId,
            p.tSendUs,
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
        codeHash: pairingCodeHash(server.pendingPairingCode!, request.requestId),
      ),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: server.port,
    );
    await _must(connectedCompleter.future, 'session established');
    expect(server.rateHz, 60);

    // At 60Hz back-to-back sends throttle: first passes, second drops.
    expect(server.sendState(ControllerState.neutral), isTrue);
    expect(server.sendState(ControllerState.neutral), isFalse);

    final rateCompleter = Completer<int>();
    server.onRateChanged = (rate) {
      if (!rateCompleter.isCompleted) rateCompleter.complete(rate);
    };
    expect(server.setRateHz(120), isTrue);
    expect(server.hasPendingConfig, isTrue);
    // Second proposal while one is outstanding is refused.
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
  });
}
