import 'dart:io';

import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/main.dart';
import 'package:mobile_client/screens/home_screen/client_discovery_section/client_discovery_list.dart';
import 'package:mobile_client/screens/home_screen/client_discovery_section/pairing_code_dialog.dart';
import 'package:mobile_client/services/server/server.dart';

void main() {
  testWidgets('list shows discovered desktops and pairs on tap', (tester) async {
    late final Server server;
    late final UdpSocket desktop;

    // Real sockets: the discovery handshake needs actual UDP traffic.
    await tester.runAsync(() async {
      server = await Server.create(port: 0, deviceName: 'Test Phone');
      desktop = await UdpSocket.create(0);
    });
    addTearDown(server.dispose);
    addTearDown(desktop.dispose);

    await tester.pumpWidget(
      AppRootProvider(
        server: server,
        child: const MaterialApp(
          home: Scaffold(body: ClientDiscoveryList()),
        ),
      ),
    );

    expect(find.text('Test PC'), findsNothing);

    /// The desktop announces itself on the network.
    await tester.runAsync(() async {
      desktop.send(
        const BroadcastPacket(987654, 'Test PC'),
        targetAddress: InternetAddress.loopbackIPv4,
        targetPort: server.port,
      );
      await Future.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();

    expect(find.text('Test PC'), findsOneWidget);

    /// Tapping the row starts the handshake and shows the compare code.
    await tester.tap(find.text('Test PC'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(PairingCodeDialog), findsOneWidget);
    expect(server.hasPendingConnection, isTrue);
    expect(
      find.text(server.pendingPairingCode!.split('').join(' ')),
      findsOneWidget,
    );

    /// Cancelling drops the request and closes the popup.
    await tester.tap(find.text('CANCEL'));
    await tester.pump();

    expect(server.hasPendingConnection, isFalse);
    expect(server.lastOutcome, PairingOutcome.cancelled);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.byType(PairingCodeDialog), findsNothing);
  });
}
