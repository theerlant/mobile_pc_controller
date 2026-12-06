import 'package:desktop_client/app/app_root_provider.dart';
import 'package:desktop_client/screens/main_screen/components/connecting_device_identifier.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

/// Pending pair-request card.
///
/// Shows the decoded compare code for one-tap numeric comparison ("does
/// your phone show the same code?"). [Match] sends the hash proof without
/// any typing; [Decline] rejects. No manual input.
class ConnectionPending extends StatefulWidget {
  const new({super.key});

  @override
  State<ConnectionPending> createState() => _ConnectionPendingState();
}

class _ConnectionPendingState extends State<ConnectionPending>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  int? _lastRequestId;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Animation<double> _progressOf(AnimationController controller) {
    return Tween(begin: 1.0, end: 0.0).animate(controller);
  }

  void _deny(BuildContext context) {
    AppRootProvider.of(context)?.client.denyPendingConnection();
  }

  void _acceptMatch(BuildContext context) {
    final client = AppRootProvider.of(context)?.client;
    if (client == null) return;
    final ok = client.acceptCompare();
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Nothing to confirm yet')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = AppRootProvider.of(context);
    if (provider == null) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: provider.client,
      builder: (context, _) {
        final client = provider.client;
        final pending = client.pendingRequest;

        _controller ??= AnimationController(
          vsync: this,
          duration: client.pendingTimeout,
        )..forward();
        if (pending?.requestId != _lastRequestId) {
          _lastRequestId = pending?.requestId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _controller?.forward(from: 0);
          });
        }

        final controller = _controller!;
        final compareCode = pending?.compareCode;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedBuilder(
              animation: controller,
              builder: (context, child) {
                return LinearProgressIndicator(
                  value: _progressOf(controller).value,
                );
              },
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  /// Request source column
                  Padding(
                    padding: AppSpacings.edgeInsetsLarge,
                    child: Column(
                      spacing: AppSpacings.paddingMedium,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const LabelText.section("PAIR REQUEST"),

                        /// Requesting device identifier
                        Expanded(
                          child: ConnectingDeviceIdentifier(
                            pending?.mobileDeviceName ?? 'Waiting…',
                            pending != null
                                ? pending.address.address
                                : 'No requests yet',
                            width:
                                300 *
                                (MediaQuery.widthOf(context) / 800).clamp(1, 3),
                          ),
                        ),
                      ],
                    ),
                  ),

                  AppDividers.vertical,

                  Expanded(
                    child: Padding(
                      padding: AppSpacings.edgeInsetsLarge,
                      child: Column(
                        spacing: AppSpacings.paddingMedium,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          /// Title
                          Row(
                            spacing: AppSpacings.paddingMedium,
                            children: [
                              const LabelText.section("CONFIRM PAIR CODE"),
                              PositionedTooltip(
                                "Check your phone shows the same code, then tap Match",
                                position: MediaQuery.widthOf(context) > 1000
                                    ? TooltipPosition.right
                                    : TooltipPosition.above,
                                child: Icon(PhosphorIconsRegular.question),
                              ),
                            ],
                          ),

                          AppCard(
                            variant: AppCardVariant.darker,
                            width: double.infinity,
                            padding: AppSpacings.edgeInsetsMedium,
                            child: Center(
                              child: Text(
                                compareCode != null
                                    ? compareCode.split('').join(' ')
                                    : '– – – – – –',
                                style: AppTextStyles.deviceName.copyWith(
                                  letterSpacing: 8.0,
                                  fontSize: 32.0,
                                ),
                              ),
                            ),
                          ),

                          const Spacer(),

                          /// Action Buttons
                          Row(
                            spacing: AppSpacings.paddingLarge,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: pending == null
                                    ? null
                                    : () => _deny(context),
                                child: const LabelText.section(
                                  "DECLINE",
                                  color: AppColors.danger,
                                ),
                              ),
                              FilledButton(
                                style: ButtonStyle(
                                  backgroundColor: WidgetStateColor.resolveWith(
                                    (_) => AppColors.success,
                                  ),
                                ),
                                onPressed:
                                    pending == null || compareCode == null
                                    ? null
                                    : () => _acceptMatch(context),
                                child: Center(
                                  child: LabelText.section(
                                    "MATCH",
                                    color: AppColors.surface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
