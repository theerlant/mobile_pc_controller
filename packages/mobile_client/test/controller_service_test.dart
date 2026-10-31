import 'dart:async';
import 'dart:io';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/controller_state_xinput_helper.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/packets/ping_packets.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:core/utils/pairing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/services/controller_service.dart';
import 'package:mobile_client/services/server.dart';

Future<T> _must<T>(Future<T> future, String what) => future.timeout(
  const Duration(seconds: 5),
  onTimeout: () => throw TimeoutException('timed out waiting for $what'),
);

Future<UdpSocket> _startDesktop(
  Server server, {
  void Function(DataPacket packet)? onData,
}) async {
  final desktop = await UdpSocket.create(0);
  desktop.listen((buffer) {
    final packet = buffer.packet;
    if (packet is ConnectRequestPacket) {
      desktop.send(
        ConnectAcknowledgePacket.verify(
          requestId: packet.requestId,
          codeHash: pairingCodeHash(
            server.pendingPairingCode!,
            packet.requestId,
          ),
        ),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: server.port,
      );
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
    } else if (packet is DataPacket) {
      onData?.call(packet);
    }
  });
  return desktop;
}

Future<void> _connect(Server server, UdpSocket desktop) async {
  final connected = Completer<void>();
  server.onConnected = (_) {
    if (!connected.isCompleted) connected.complete();
  };
  expect(
    server.connect(
      address: InternetAddress.loopbackIPv4,
      port: desktop.port,
      targetDeviceId: 999,
      targetDeviceName: 'Test PC',
    ),
    isTrue,
  );
  await _must(connected.future, 'session established');
}

void main() {
  test('sends controller changes while connected', () async {
    final server = await Server.create(port: 0, deviceName: 'Test Phone');
    final controller = ControllerService(server)..start();
    addTearDown(server.dispose);
    addTearDown(controller.dispose);

    final data = Completer<DataPacket>();
    final desktop = await _startDesktop(
      server,
      onData: (packet) {
        if (packet.stateData.xinputGuide && !data.isCompleted) {
          data.complete(packet);
        }
      },
    );
    addTearDown(desktop.dispose);

    await _connect(server, desktop);
    controller.state.setXInputGuide(true);

    final packet = await _must(data.future, 'guide state packet');
    expect(packet.stateData.xinputGuide, isTrue);
  });

  test('seeds the current state on connect and resets on disconnect', () async {
    final server = await Server.create(port: 0, deviceName: 'Test Phone');
    final controller = ControllerService(server)..start();
    addTearDown(server.dispose);
    addTearDown(controller.dispose);

    final data = Completer<DataPacket>();
    final desktop = await _startDesktop(
      server,
      onData: (packet) {
        if (!data.isCompleted) data.complete(packet);
      },
    );
    addTearDown(desktop.dispose);

    controller.state.setXInputGuide(true);
    await _connect(server, desktop);

    final packet = await _must(data.future, 'current state');
    expect(packet.stateData.xinputGuide, isTrue);

    expect(server.disconnect(), isTrue);
    await Future.delayed(const Duration(milliseconds: 50));
    expect(
      controller.state.state.toBytes().toString(),
      ControllerState.neutral.toBytes().toString(),
    );
  });
}
