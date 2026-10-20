import 'package:flutter/material.dart';
import 'package:mobile_client/main.dart';
import 'package:mobile_client/screens/home_screen/client_discovery_section/pairing_code_dialog.dart';
import 'package:mobile_client/services/server/server.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

/// List of the desktops discovered on the local network.
///
/// The rows are a pure projection of [Server.discoveredPeers]. What a tap
/// *means* is decided here — the pairing handshake is started and its
/// outcome reported — and handed down as a plain callback, so the row
/// itself stays a reusable piece of presentation.
class ClientDiscoveryList extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final server = AppRootProvider.of(context)?.server;
    if (server == null) return const SizedBox.shrink();

    // The server is a ChangeNotifier: peers come and go while the list is
    // on screen, so rebuild on every notification.
    return ListenableBuilder(
      listenable: server,
      builder: (context, _) {
        final peers = server.discoveredPeers;

        return AppCard(
          variant: .darker,
          child: ClipRRect(
            borderRadius: AppBorders.radiusLarge,
            child: ListView.separated(
              itemCount: peers.length,
              padding: AppSpacings.edgeInsetsMedium,
              itemBuilder: (context, index) {
                final peer = peers[index];
                return DiscoveredClientEntry(
                  peer: peer,
                  onTap: () => _pair(context, server, peer),
                );
              },
              separatorBuilder: (context, index) =>
                  const SizedBox(height: AppSpacings.paddingMedium),
            ),
          ),
        );
      },
    );
  }

  /// Start the pairing handshake with [peer] and keep the compare-code
  /// popup up until the desktop answers, declines, or the request times out.
  Future<void> _pair(
    BuildContext context,
    Server server,
    DiscoveredPeer peer,
  ) async {
    final started = server.connectToDiscovered(peer.deviceId);
    if (!started) {
      _report(context, _rejectionReason(server));
      return;
    }

    if (!context.mounted) return;

    final outcome = await showDialog<PairingOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PairingCodeDialog(server: server, peer: peer),
    );

    if (outcome == null) return;
    if (outcome == PairingOutcome.connected) return;
    if (outcome == PairingOutcome.cancelled) return;

    if (!context.mounted) return;
    _report(context, _failureMessage(outcome, peer));
  }

  /// Why the handshake could not even be started.
  String _rejectionReason(Server server) {
    if (server.isConnected) return "Already connected to a device";
    if (server.hasPendingConnection) {
      return "Already pairing with another device";
    }
    return "That device is no longer reachable";
  }

  /// The message for a handshake that ended without pairing.
  String _failureMessage(PairingOutcome outcome, DiscoveredPeer peer) {
    switch (outcome) {
      case PairingOutcome.denied:
        return "${peer.deviceName} declined the request";
      case PairingOutcome.verificationFailed:
        return "The codes did not match, try again";
      case PairingOutcome.timeout:
        return "Timed out waiting for ${peer.deviceName}";
      case PairingOutcome.none:
      case PairingOutcome.connected:
      case PairingOutcome.cancelled:
        return "Pairing failed";
    }
  }

  void _report(BuildContext context, String message) {
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }
}

/// One discovered desktop.
///
/// Presentational only: the row reports the tap, the caller decides what
/// pairing means.
class DiscoveredClientEntry extends StatelessWidget {
  const new({required this.peer, required this.onTap, super.key});

  final DiscoveredPeer peer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onTap,
      style: ButtonStyle(
        backgroundColor: const WidgetStatePropertyAll(AppColors.surface),
        iconColor: const WidgetStatePropertyAll(AppColors.labelText),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: AppSpacings.paddingXLarge,
            vertical: AppSpacings.paddingSmall,
          ),
        ),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(
            side: AppBorders.cardBorderSide,
            borderRadius: AppBorders.radiusMedium,
          ),
        ),
      ),
      child: SizedBox(
        height: 80,
        child: Row(
          spacing: AppSpacings.paddingLarge,
          children: [
            const Icon(PhosphorIconsRegular.monitor, size: 38.0),
            Column(
              mainAxisAlignment: .center,
              crossAxisAlignment: .start,
              children: [
                BodyText.large(
                  peer.deviceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                LabelText.item("${peer.address.address}:${peer.port}"),
              ],
            ),
            const Spacer(),
            const LabelText.section("Tap to pair"),
          ],
        ),
      ),
    );
  }
}
