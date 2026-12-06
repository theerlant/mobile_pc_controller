import 'package:desktop_client/app/app_root_provider.dart';
import 'package:desktop_client/screens/main_screen/components/connecting_device_identifier.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

class ConnectionConnected extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(flex: 3, child: const ConnectionInfo()),
        AppDividers.vertical,
        Expanded(child: const ConnectionStatus()),
      ],
    );
  }
}

class ConnectionInfo extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = AppRootProvider.of(context);
    if (provider == null) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: provider.client,
      builder: (context, _) {
        final peer = provider.client.connectedPeer;
        return Padding(
          padding: AppSpacings.edgeInsetsLarge,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacings.paddingLarge,
            children: [
              const LabelText.section("Connected"),
              Expanded(
                child: Row(
                  spacing: AppSpacings.paddingMedium,
                  children: [
                    Expanded(
                      flex: 3,
                      child: ConnectingDeviceIdentifier(
                        peer?.deviceName ?? '…',
                        peer != null ? peer.address.address : '…',
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: AppCard(
                        variant: AppCardVariant.darker,
                        padding: AppSpacings.edgeInsetsMedium,
                        child: Column(
                          children: [
                            Row(
                              spacing: AppSpacings.paddingSmall,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const LabelText.item("FREQ"),
                                PositionedTooltip(
                                  "Input frequency setting from the connected device.\nReal frequency depends on network condition.",
                                  position: TooltipPosition.above,
                                  child: Icon(
                                    PhosphorIconsRegular.info,
                                    size: 24.0,
                                  ),
                                ),
                              ],
                            ),
                            Expanded(
                              child: Center(
                                child: BodyText(
                                  provider.client.feederRateHz == null
                                      ? "—"
                                      : "${provider.client.feederRateHz} Hz",
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Right side column that shows current connection status.
/// Consisting of summarized network condition and measured latency.
/// Also as an entry to disconnect from the connection.
class ConnectionStatus extends StatelessWidget {
  const new({super.key});

  Widget _statusOverall() {
    return Padding(
      padding: AppSpacings.edgeInsetsLarge,
      child: Row(
        spacing: AppSpacings.paddingLarge,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          PhosphorIcon(
            PhosphorIconsDuotone.wifiMedium,
            color: AppColors.bodyText,
            duotoneSecondaryColor: AppColors.primary,
            duotoneSecondaryOpacity: 1.0,
          ),
          const LabelText.item("FAIR"),
        ],
      ),
    );
  }

  Widget _statusLatency(int? oneWayUs) {
    return Padding(
      padding: AppSpacings.edgeInsetsLarge,
      child: Row(
        spacing: AppSpacings.paddingLarge,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const LabelText.section("LAT", textAlign: TextAlign.end),
          LabelText.item(
            oneWayUs == null
                ? "—"
                : "${(oneWayUs / 1000).toStringAsFixed(1)} MS",
          ),
        ],
      ),
    );
  }

  Widget _disconnectButton(BuildContext context) {
    return Padding(
      padding: AppSpacings.edgeInsetsLarge,
      child: PositionedTooltip(
        "Disconnect",
        position: TooltipPosition.above,
        child: OutlinedButton(
          onPressed: () => AppRootProvider.of(context)?.client.disconnect(),
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: AppBorders.radiusLarge / 2,
            ),
            side: BorderSide(color: AppColors.danger),
          ),
          child: Padding(
            padding: AppSpacings.edgeInsetsMedium,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(PhosphorIconsBold.signOut, size: 24.0),
                Icon(PhosphorIconsBold.x, size: 24.0),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = AppRootProvider.of(context);
    if (provider == null) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: provider.client,
      builder: (context, _) {
        return Column(
          children: [
            _statusOverall(),
            AppDividers.horizontal,
            _statusLatency(provider.client.lastOneWayUs),
            const Spacer(),
            _disconnectButton(context),
          ],
        );
      },
    );
  }
}
