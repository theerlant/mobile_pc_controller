import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mobile_client/app/app_services_scope.dart';
import 'package:mobile_client/components/pulsing_light_dot.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

class DeviceConnectionContainer extends StatelessWidget {
  const DeviceConnectionContainer({super.key});

  @override
  Widget build(BuildContext context) {
    final server = AppServicesScope.of(context).server;

    return ListenableBuilder(
      listenable: server,
      builder: (context, _) {
        final peer = server.connectedPeer;
        final child = peer == null
            ? const _DisconnectedNetwork()
            : _ConnectedNetwork(
                peerName: peer.deviceName,
                ipAddress: peer.address.address,
                onDisconnect: server.disconnect,
              );

        return AppCard(child: child);
      },
    );
  }
}

class _DisconnectedNetwork extends StatelessWidget {
  const new();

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
    required this.onDisconnect,
  });

  final String peerName;
  final String ipAddress;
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

        const _LiveIndicator(),

        const SizedBox(width: AppSpacings.paddingXLarge),
        Padding(
          padding: AppSpacings.edgeInsetsMedium,
          child: _disconnectButton(onPressed: onDisconnect),
        ),
      ],
    );
  }
}

class _LiveIndicator extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: AppSpacings.paddingMedium,
      children: const [PulsingLightDot(), LabelText.item("LIVE")],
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
