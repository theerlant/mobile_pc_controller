import 'dart:async';
import 'dart:io';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/controller_state_notifier.dart';
import 'package:core/controller_state/src/generic_state.dart';
import 'package:core/controller_state/src/xinput_state.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:desktop_client/services/client.dart';
import 'package:desktop_client/services/controller_service.dart';
import 'package:flutter_test/flutter_test.dart';

Future<T> _must<T>(Future<T> future, String what) => future.timeout(
  const Duration(seconds: 5),
  onTimeout: () => throw TimeoutException('timed out waiting for $what'),
);

ControllerState _stateWithButtons(int buttons) => ControllerState(
  genericState: GenericInputState(
    x: 0,
    y: 0,
    z: 0,
    rx: 0,
    ry: 0,
    rz: 0,
    buttons: buttons,
    dpad: -1,
  ),
  xinputState: XInputState.neutral,
);

Future<void> _pair(Client client, UdpSocket mobile) async {
  const requestId = 424242;
  const sessionToken = 0x0BADF00D;

  final pending = Completer<void>();
  client.onPendingConnection = (_) {
    if (!pending.isCompleted) pending.complete();
  };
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
  await _must(pending.future, 'pending request');
  expect(client.verifyCode('123456'), isTrue);

  final connected = Completer<void>();
  client.onConnected = (_) {
    if (!connected.isCompleted) connected.complete();
  };
  mobile.send(
    const ConnectFinalPacket(requestId, true),
    targetAddress: InternetAddress.loopbackIPv4,
    targetPort: client.port,
  );
  await _must(connected.future, 'session established');
}

void main() {
  test('applies inbound data and forwards it', () async {
    final client = await Client.create(port: 0, deviceName: 'Test PC');
    final controller = ControllerService(client)..start();
    addTearDown(client.dispose);
    addTearDown(controller.dispose);

    final mobile = await UdpSocket.create(0);
    addTearDown(mobile.dispose);
    await _pair(client, mobile);

    final expected = _stateWithButtons(42);
    final forwarded = Completer<ControllerState>();
    controller.onState = (state) {
      if (!forwarded.isCompleted) forwarded.complete(state);
    };

    mobile.send(
      DataPacket(1, 0x0BADF00D, expected),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: client.port,
    );

    final state = await _must(forwarded.future, 'forwarded state');
    expect(state.toBytes(), expected.toBytes());
    // Compared by bytes: the sub-states don't define ==.
    expect(
      controller.state.state.toBytes().toString(),
      expected.toBytes().toString(),
    );
    expect(controller.state.state.genericState.buttons, 42);
  });

  test('resets to neutral when the session ends', () async {
    final client = await Client.create(port: 0, deviceName: 'Test PC');
    final controller = ControllerService(client)..start();
    addTearDown(client.dispose);
    addTearDown(controller.dispose);

    final mobile = await UdpSocket.create(0);
    addTearDown(mobile.dispose);
    await _pair(client, mobile);

    final applied = Completer<void>();
    controller.onState = (_) {
      if (!applied.isCompleted) applied.complete();
    };
    mobile.send(
      DataPacket(1, 0x0BADF00D, _stateWithButtons(42)),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: client.port,
    );
    await _must(applied.future, 'applied state');
    expect(controller.state.state.genericState.buttons, 42);

    final disconnected = Completer<void>();
    client.onDisconnected = (_) {
      if (!disconnected.isCompleted) disconnected.complete();
    };
    mobile.send(
      const DisconnectPacket(0x0BADF00D),
      targetAddress: InternetAddress.loopbackIPv4,
      targetPort: client.port,
    );
    await _must(disconnected.future, 'remote disconnect');

    expect(
      controller.state.state.toBytes().toString(),
      ControllerState.neutral.toBytes().toString(),
    );
  });

  test('keeps an injected notifier alive after dispose', () async {
    final client = await Client.create(port: 0, deviceName: 'Test PC');
    addTearDown(client.dispose);

    final notifier = ControllerStateNotifier();
    addTearDown(notifier.dispose);
    final controller = ControllerService(client, state: notifier)..start();

    controller.dispose();

    expect(
      () => notifier.replaceState(ControllerState.neutral),
      returnsNormally,
    );
  });
}
