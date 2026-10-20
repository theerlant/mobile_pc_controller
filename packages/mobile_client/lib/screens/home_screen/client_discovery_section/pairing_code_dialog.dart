import 'package:flutter/material.dart';
import 'package:mobile_client/services/server/server.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

/// Popup shown while the pairing handshake with a desktop is in flight.
///
/// Displays the 6-digit compare code the desktop shows as well ("do both
/// screens show the same digits?"), a progress bar that depletes over
/// [Server.ackTimeout] — the same budget the server gives the request — and
/// a cancel button that drops the request so the desktop clears its prompt
/// too.
///
/// Pops with the [PairingOutcome] that ended the handshake, so the caller
/// can report what happened.
class PairingCodeDialog extends StatefulWidget {
  const PairingCodeDialog({
    required this.server,
    required this.peer,
    super.key,
  });

  final Server server;
  final DiscoveredPeer peer;

  @override
  State<PairingCodeDialog> createState() => _PairingCodeDialogState();
}

class _PairingCodeDialogState extends State<PairingCodeDialog>
    with SingleTickerProviderStateMixin {
  /// Counts the request budget down; drives the progress bar.
  late final AnimationController _countdown;

  /// Guards against popping twice (the outcome can land while we are
  /// already closing).
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    debugPrint('DBG dialog initState');
    _countdown = AnimationController(
      vsync: this,
      duration: widget.server.ackTimeout,
    )..forward();
  }

  @override
  void dispose() {
    debugPrint('DBG dialog dispose');
    _countdown.dispose();
    super.dispose();
  }

  /// Close the popup once the handshake ended, handing the outcome back to
  /// the caller.
  void _closeWith(PairingOutcome outcome) {
    if (_closing) return;
    _closing = true;
    debugPrint('DBG closeWith $outcome');

    // Popping during a build would throw: defer to the end of the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('DBG postFrame mounted=$mounted');
      if (!mounted) return;
      final navigator = Navigator.of(context);
      debugPrint('DBG popping canPop=${navigator.canPop()}');
      navigator.pop(outcome);
      debugPrint('DBG pop returned');
    });
  }

  /// Drop the request. The server tells the desktop to clear its prompt,
  /// and the resulting [PairingOutcome.cancelled] closes this popup.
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
      final seconds = (remaining * widget.server.ackTimeout.inSeconds).ceil();

      return Column(
        spacing: AppSpacings.paddingSmall,
        children: [
          ClipRRect(
            borderRadius: AppBorders.fieldRadius,
            child: LinearProgressIndicator(
              value: remaining,
              minHeight: 6.0,
              backgroundColor: AppColors.border,
              color: AppColors.primary,
            ),
          ),
          LabelText.item("Expires in ${seconds}s"),
        ],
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
    final code = server.pendingPairingCode ?? '– – – – – –';

    return PopScope(
      // The request may only be dropped through the cancel button, so the
      // desktop is always told to clear its prompt.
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
            child: Padding(
              padding: AppSpacings.edgeInsetsLarge,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacings.paddingMedium,
                children: [
                  Row(
                    spacing: AppSpacings.paddingMedium,
                    children: [
                      const Icon(PhosphorIconsRegular.monitor, size: 28.0),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: .start,
                          children: [
                            const LabelText.section("PAIR WITH"),
                            BodyText.large(
                              widget.peer.deviceName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const BodyText.large(
                    "Does your PC show the same code?",
                    textAlign: .center,
                  ),
                  _codeCard(code),
                  _countdownBar(),
                  _cancelButton(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
