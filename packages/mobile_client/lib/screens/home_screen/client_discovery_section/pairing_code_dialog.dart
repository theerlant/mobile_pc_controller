import 'package:flutter/material.dart';
import 'package:mobile_client/services/server.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

/// Popup shown while the pairing handshake with a desktop is in flight.
///
/// Pops with the [PairingOutcome] that ended the handshake.
class PairingCodeDialog extends StatefulWidget {
  const PairingCodeDialog({required this.server, super.key});

  final Server server;

  @override
  State<PairingCodeDialog> createState() => _PairingCodeDialogState();
}

class _PairingCodeDialogState extends State<PairingCodeDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _countdown;
  late final Duration _budget;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    final expiresAt = widget.server.pendingExpiresAt;
    final remaining = expiresAt == null
        ? widget.server.ackTimeout
        : expiresAt.difference(DateTime.now());
    _budget = remaining > Duration.zero
        ? remaining
        : const Duration(milliseconds: 1);
    _countdown = AnimationController(vsync: this, duration: _budget)..forward();
  }

  @override
  void dispose() {
    _countdown.dispose();
    super.dispose();
  }

  void _closeWith(PairingOutcome outcome) {
    if (_closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pop(outcome);
    });
  }

  void _cancel() => widget.server.cancelPendingConnection();

  Widget _codeCard(String code) => AppCard(
    variant: .darker,
    width: double.infinity,
    padding: AppSpacings.edgeInsetsMedium,
    child: Center(
      child: Text(
        code.split('').join(' '),
        style: AppTextStyles.deviceName.copyWith(
          letterSpacing: 8.0,
          fontSize: 32.0,
        ),
      ),
    ),
  );

  Widget _countdownBar() => AnimatedBuilder(
    animation: _countdown,
    builder: (context, _) {
      final remaining = 1.0 - _countdown.value;

      return ClipRRect(
        borderRadius: AppBorders.fieldRadius,
        child: LinearProgressIndicator(
          value: remaining,
          minHeight: 10.0,
          backgroundColor: AppColors.border,
          color: AppColors.primary,
        ),
      );
    },
  );

  Widget _cancelButton() => FilledButton(
    onPressed: _cancel,
    style: ButtonStyle(
      backgroundColor: const WidgetStatePropertyAll(AppColors.surfaceBrighter),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: AppBorders.radiusMedium),
      ),
    ),
    child: const SizedBox(
      width: double.infinity,
      child: Center(child: LabelText.section("CANCEL")),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final server = widget.server;
    final target = server.pendingTarget;
    final code = server.pendingPairingCode ?? '– – – – – –';

    return PopScope(
      canPop: false,
      child: ListenableBuilder(
        listenable: server,
        builder: (context, _) {
          final outcome = server.lastOutcome;
          if (outcome != PairingOutcome.none) _closeWith(outcome);

          return Dialog(
            backgroundColor: AppColors.surface,
            shape: const RoundedRectangleBorder(
              borderRadius: AppBorders.radiusLarge,
              side: AppBorders.cardBorderSide,
            ),
            clipBehavior: .antiAlias,
            child: Column(
              mainAxisSize: .min,
              children: [
                _countdownBar(),
                Padding(
                  padding: AppSpacings.edgeInsetsLarge,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: .start,
                    children: [
                      const LabelText.section("PAIR WITH DEVICE"),
                      BodyText.large(
                        target?.deviceName ?? 'Desktop',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSpacings.paddingLarge),
                      const BodyText.large(
                        "Check the pair code on your computer",
                        textAlign: .center,
                      ),
                      const SizedBox(height: AppSpacings.paddingMedium),
                      _codeCard(code),
                      const SizedBox(height: AppSpacings.paddingLarge),
                      _cancelButton(),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
