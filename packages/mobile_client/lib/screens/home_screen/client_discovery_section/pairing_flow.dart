import 'package:flutter/material.dart';
import 'package:mobile_client/screens/home_screen/client_discovery_section/pairing_code_dialog.dart';
import 'package:mobile_client/services/server.dart';

/// Start pairing with a discovered desktop and show its compare code.
Future<void> pairWithDiscovered(
  BuildContext context,
  Server server,
  DiscoveredPeer peer,
) async {
  if (!server.connectToDiscovered(peer.deviceId)) {
    _report(context, _rejectionReason(server));
    return;
  }
  await _showPairingDialog(context, server, peer.deviceName);
}

/// Start pairing with a manually entered endpoint.
Future<void> pairManually(
  BuildContext context,
  Server server, {
  required String host,
  required int port,
}) async {
  final result = await server.connectManual(host: host, port: port);
  if (!context.mounted) return;

  switch (result) {
    case ManualConnectResult.started:
      break;
    case ManualConnectResult.busy:
      _report(context, _rejectionReason(server));
      return;
    case ManualConnectResult.invalidHost:
      _report(context, 'Enter a valid IP address or host name');
      return;
    case ManualConnectResult.sendFailed:
      _report(context, 'Could not send the connection request');
      return;
  }

  await _showPairingDialog(
    context,
    server,
    server.pendingTarget?.deviceName ?? host,
  );
}

Future<void> _showPairingDialog(
  BuildContext context,
  Server server,
  String deviceName,
) async {
  final outcome = await showDialog<PairingOutcome>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PairingCodeDialog(server: server),
  );

  if (outcome == null) return;
  if (outcome == PairingOutcome.connected) return;
  if (outcome == PairingOutcome.cancelled) return;

  if (!context.mounted) return;
  _report(context, _failureMessage(outcome, deviceName));
}

String _rejectionReason(Server server) {
  if (server.isConnected) return 'Already connected to a device';
  if (server.hasPendingConnection) {
    return 'Already pairing with another device';
  }
  return 'That device is no longer reachable';
}

String _failureMessage(PairingOutcome outcome, String deviceName) {
  return switch (outcome) {
    PairingOutcome.denied => '$deviceName declined the request',
    PairingOutcome.verificationFailed => 'The codes did not match, try again',
    PairingOutcome.timeout => 'Timed out waiting for $deviceName',
    PairingOutcome.none ||
    PairingOutcome.connected ||
    PairingOutcome.cancelled => 'Pairing failed',
  };
}

void _report(BuildContext context, String message) {
  ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(message)));
}
