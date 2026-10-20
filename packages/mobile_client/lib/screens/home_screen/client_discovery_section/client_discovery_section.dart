import 'package:flutter/material.dart';
import 'package:mobile_client/main.dart';
import 'package:mobile_client/screens/home_screen/client_discovery_section/client_discovery_list.dart';
import 'package:mobile_client/screens/home_screen/client_discovery_section/client_discovery_waiting.dart';
import 'package:mobile_client/screens/home_screen/home_screen_const.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

class ClientDiscoverySection extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final server = AppRootProvider.of(context)?.server;

    if (server == null) {
      return Center(child: BodyText.xLarge("AppRootProvider is missing!"));
    }

    return Row(
      spacing: AppSpacings.paddingMedium,
      children: [
        /// Left side content
        Expanded(
          // The server is a ChangeNotifier: desktops show up while this
          // section is on screen, so the waiting/list switch has to
          // rebuild when the discovered peers change.
          child: ListenableBuilder(
            listenable: server,
            builder: (context, _) => server.discoveredPeers.isEmpty
                ? const ClientDiscoveryWaiting()
                : const ClientDiscoveryList(),
          ),
        ),

        /// Right side buttons
        SizedBox(
          width: rightContainerWidth,
          child: Column(
            spacing: AppSpacings.paddingMedium,
            children: [
              OutlinedButton(
                onPressed: () {},
                child: const Column(
                  spacing: AppSpacings.paddingMedium,
                  children: [
                    Icon(PhosphorIconsRegular.textbox, size: 24.0),
                    LabelText.item("Manual Connect", textAlign: .center),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () {},
                child: SizedBox(
                  width: double.infinity,
                  child: const Column(
                    spacing: AppSpacings.paddingMedium,
                    children: [
                      Icon(PhosphorIconsRegular.question, size: 24.0),
                      LabelText.item("Guide", textAlign: .center),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
