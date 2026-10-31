import 'package:flutter/material.dart';
import 'package:mobile_client/app/app_services_scope.dart';
import 'package:mobile_client/components/pulsing_light_dot.dart';
import 'package:mobile_client/screens/home_screen/client_discovery_section/pairing_flow.dart';
import 'package:mobile_client/services/server.dart';
import 'package:ui/ui.dart';

/// List of the desktops discovered on the local network.
class ClientDiscoveryList extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final server = AppServicesScope.of(context).server;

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
                  onTap: () => pairWithDiscovered(context, server, peer),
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
}

/// One discovered desktop.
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
        padding: const WidgetStatePropertyAll(AppSpacings.edgeInsetsSmall),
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
            const PulsingLightDot(),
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
            const SizedBox(width: AppSpacings.paddingSmall),
          ],
        ),
      ),
    );
  }
}
