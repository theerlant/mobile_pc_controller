import 'package:desktop_client/app/app_root_provider.dart';
import 'package:desktop_client/screens/main_screen/connection_section/items/connection_connected.dart';
import 'package:desktop_client/screens/main_screen/connection_section/items/connection_connecting.dart';
import 'package:desktop_client/screens/main_screen/connection_section/items/connection_pending.dart';
import 'package:desktop_client/screens/main_screen/connection_section/items/connection_waiting.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

class ConnectionSection extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = AppRootProvider.of(context);
    if (provider == null) return const SizedBox.shrink();

    final heightScale = (MediaQuery.sizeOf(context).height / 800).clamp(1, 3);

    // The client is a ChangeNotifier: rebuild the card on every
    // connection-lifecycle change (pending / verifying / connected).
    return ListenableBuilder(
      listenable: provider.client,
      builder: (context, _) {
        final client = provider.client;
        final child = client.isConnected
            ? const ConnectionConnected()
            : client.pendingRequest != null
            ? (client.isVerifying
                  ? const ConnectionConnecting()
                  : const ConnectionPending())
            : const ConnectionWaiting();

        return AppCard(
          height: 200.0 * heightScale,
          child: ClipRRect(
            borderRadius: AppBorders.radiusLarge,
            child: AnimatedSwitcher(
              duration: Durations.long1,
              transitionBuilder: (child, animation) {
                // Check if this specific child is the one entering or exiting
                final isEntering =
                    animation.status == AnimationStatus.forward ||
                    animation.status == AnimationStatus.completed;

                // Use different Tweens depending on the entry/exit state
                final slideTween = isEntering
                    ? Tween<Offset>(
                        begin: const Offset(0.0, -1.0),
                        end: Offset.zero,
                      ) // Slides UP from bottom when entering
                    : Tween<Offset>(
                        begin: const Offset(0.0, 1.0),
                        end: Offset.zero,
                      ); // Slides UP to the top when exiting

                return SlideTransition(
                  position: slideTween.animate(
                    CurvedAnimation(parent: animation, curve: Curves.easeInOut),
                  ),
                  child: child,
                );
              },
              child: KeyedSubtree(
                key: ValueKey(child.runtimeType),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}
