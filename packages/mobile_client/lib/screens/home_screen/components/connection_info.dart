import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mobile_client/main.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

class DeviceConnectionContainer extends StatelessWidget {
  const DeviceConnectionContainer({super.key});

  @override
  Widget build(BuildContext context) {
    final server = AppRootProvider.of(context)?.server;

    if (server == null) {
      return const Center(
        child: BodyText.large(
          "AppRootProvider is missing.",
          color: AppColors.danger,
        ),
      );
    }

    late final Widget child;

    if (server.isConnected && server.connectedPeer != null) {
      child = _ConnectedNetwork(
        peerName: "NgisingPC",
        ipAddress: "192.168.101.12",
        latencyMs: 9,
        onDisconnect: () {},
      );
    } else {
      child = _DisconnectedNetwork();
    }

    return AppCard(child: child);
  }
}

class _DisconnectedNetwork extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: AppSpacings.paddingXLarge),
        Transform.rotate(
          angle: -math.pi / 4,
          child: Icon(PhosphorIconsRegular.gameController, size: 32.0),
        ),
        const SizedBox(width: AppSpacings.paddingXLarge),
        Column(
          mainAxisAlignment: .center,
          crossAxisAlignment: .start,
          children: [
            LabelText.section("Standby".toUpperCase()),
            BodyText.large("Connect to a device to start"),
          ],
        ),
      ],
    );
  }
}

class _ConnectedNetwork extends StatelessWidget {
  const new({
    required this.peerName,
    required this.ipAddress,
    required this.latencyMs,
    required this.onDisconnect,
  });

  final String peerName;
  final String ipAddress;

  final int latencyMs;

  final void Function() onDisconnect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Row(
          children: [
            const SizedBox(width: AppSpacings.paddingXLarge),
            Icon(PhosphorIconsRegular.desktop, size: 32.0),
            const SizedBox(width: AppSpacings.paddingXLarge),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacings.gapTiny,
              children: [
                const LabelText.item("CONNECTED"),
                Row(
                  spacing: AppSpacings.paddingMedium,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    BodyText.title(peerName),
                    LabelText.section(
                      "@$ipAddress",
                      color: AppColors.labelText.withAlpha(220),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),

        const Spacer(),

        NetworkLatency(latencyMs: latencyMs),

        const SizedBox(width: AppSpacings.paddingXLarge),
        Padding(
          padding: AppSpacings.edgeInsetsMedium,
          child: _disconnectButton(onPressed: () {}),
        ),
      ],
    );
  }
}

/// Display the current network health and average latency.
class NetworkLatency extends StatelessWidget {
  const new({super.key, required this.latencyMs});

  final int latencyMs;

  Widget _netIconBuilder() {
    final IconData icon;
    if (latencyMs < 10) {
      icon = PhosphorIconsDuotone.wifiHigh;
    } else if (latencyMs < 18) {
      icon = PhosphorIconsDuotone.wifiMedium;
    } else if (latencyMs < 30) {
      icon = PhosphorIconsDuotone.wifiLow;
    } else {
      icon = PhosphorIconsDuotone.wifiNone;
    }

    return PhosphorIcon(
      icon,
      duotoneSecondaryOpacity: 1.0,
      duotoneSecondaryColor: AppColors.primary,
      color: AppColors.labelText,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: AppSpacings.paddingMedium,
      children: [LabelText.item("$latencyMs MS"), _netIconBuilder()],
    );
  }
}

Widget _disconnectButton({required void Function() onPressed}) => FilledButton(
  onPressed: onPressed,
  style: FilledButton.styleFrom(
    backgroundColor: AppColors.danger,
    iconColor: AppColors.bodyText,
    iconSize: 22.0,
    padding: AppSpacings.edgeInsetsSymmetricTallLarge,
    shape: RoundedRectangleBorder(borderRadius: AppBorders.radiusLarge / 2),
  ),
  child: SizedBox(
    height: double.infinity,
    child: Row(
      spacing: AppSpacings.paddingSmall,
      children: [Icon(PhosphorIconsBold.signOut, size: 24.0)],
    ),
  ),
);
