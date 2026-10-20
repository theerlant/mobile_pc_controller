import 'package:flutter/material.dart';
import 'package:mobile_client/main.dart';
import 'package:mobile_client/screens/home_screen/client_discovery_section/client_discovery_section.dart';
import 'package:mobile_client/screens/home_screen/components/connection_info.dart';
import 'package:mobile_client/screens/home_screen/home_screen_const.dart';
import 'package:mobile_client/screens/home_screen/layout_selection_section/layout_selection_section.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Widget _topRow() => Row(
    spacing: AppSpacings.paddingMedium,
    children: [
      Expanded(
        child: SizedBox(
          width: double.infinity,
          height: 72.0,
          child: DeviceConnectionContainer(),
        ),
      ),
      SizedBox(
        width: rightContainerWidth,
        height: 72.0,
        child: TextButton(
          onPressed: () {},
          child: Icon(PhosphorIconsRegular.gearSix, size: 24.0),
        ),
      ),
    ],
  );

  Widget _bottomExpandedContent({required Widget child}) =>
      Expanded(child: child);

  @override
  Widget build(BuildContext context) {
    final server = AppRootProvider.of(context)?.server;

    if (server == null) {
      return Center(child: Text("AppRootProvider is missing!"));
    }

    return SafeArea(
      child: Padding(
        padding: AppSpacings.edgeInsetsRegular,
        child: Column(
          spacing: AppSpacings.paddingMedium,
          children: [
            _topRow(),
            _bottomExpandedContent(
              // The server is a ChangeNotifier: the bottom half swaps
              // between discovery and layout selection as the session
              // state changes, so it has to rebuild on every notification.
              child: ListenableBuilder(
                listenable: server,
                builder: (context, _) =>
                    (server.connectedPeer != null && server.isConnected)
                    ? const LayoutSelectionSection()
                    : const ClientDiscoverySection(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
