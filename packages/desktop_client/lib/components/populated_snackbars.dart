import 'dart:async';

import 'package:desktop_client/main.dart';
import 'package:desktop_client/services/client/client.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

/// Watches the [Client] and shows a Windows-style notification card docked
/// to the bottom-right on connected → disconnected transitions.
/// Invisible otherwise.
class PopulatedSnackbars extends StatefulWidget {
  const new({super.key});

  @override
  State<PopulatedSnackbars> createState() => _PopulatedSnackbarsState();
}

class _PopulatedSnackbarsState extends State<PopulatedSnackbars>
    with SingleTickerProviderStateMixin {
  Client? _client;
  bool _wasConnected = false;
  String _lastName = '';

  OverlayEntry? _toast;
  AnimationController? _toastController;
  Timer? _toastTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final client = AppRootProvider.of(context)?.client;
    if (client != _client) {
      _client?.removeListener(_onClient);
      _client = client;
      _client?.addListener(_onClient);
      _onClient();
    }
  }

  @override
  void dispose() {
    _client?.removeListener(_onClient);
    _dismissToast();
    super.dispose();
  }

  void _onClient() {
    final peer = _client?.connectedPeer;
    if (peer != null) {
      // Remember the name now: by the time the disconnect transition
      // fires, the client has already cleared the peer.
      _lastName = peer.deviceName;
      _wasConnected = true;
      return;
    }
    if (_wasConnected) {
      _wasConnected = false;
      if (!mounted) return;
      _showToast(_lastName);
    }
  }

  void _showToast(String deviceName) {
    _dismissToast(immediate: true);

    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _toastController = controller;

    final entry = OverlayEntry(
      builder: (_) => Positioned(
        right: 16.0,
        bottom: 16.0,
        width: 320.0,
        child: GestureDetector(
          onTap: () => _dismissToast(),
          child: FadeTransition(
            opacity: CurvedAnimation(
              parent: controller,
              curve: Curves.easeOut,
            ),
            child: SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0.3, 0.0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: controller,
                      curve: Curves.easeOut,
                    ),
                  ),
              child: Material(
                color: AppColors.surface,
                shape: const RoundedRectangleBorder(
                  side: AppBorders.cardBorderSide,
                  borderRadius: AppBorders.radiusLarge,
                ),
                elevation: 8.0,
                child: Padding(
                  padding: AppSpacings.edgeInsetsLarge,
                  child: Row(
                    spacing: AppSpacings.paddingMedium,
                    children: [
                      const Icon(
                        Icons.wifi_off,
                        color: AppColors.danger,
                        size: 28.0,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const BodyText('Device disconnected'),
                            LabelText.item(deviceName),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    _toast = entry;
    Overlay.of(context).insert(entry);
    controller.forward();
    _toastTimer = Timer(const Duration(seconds: 3), _dismissToast);
  }

  void _dismissToast({bool immediate = false}) {
    _toastTimer?.cancel();
    _toastTimer = null;
    final entry = _toast;
    final controller = _toastController;
    _toast = null;
    _toastController = null;
    if (entry == null) {
      controller?.dispose();
      return;
    }
    if (immediate || !mounted) {
      entry.remove();
      controller?.dispose();
      return;
    }
    controller
        ?.reverse()
        .then((_) => entry.remove())
        .catchError((_) {})
        .whenComplete(() => controller.dispose());
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
