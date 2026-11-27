import 'package:flutter/material.dart';
// import 'package:mobile_client/app/app_services_scope.dart';
// import 'package:mobile_client/screens/home_screen/client_discovery_section/client_discovery_section.dart';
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

  @override
  Widget build(BuildContext context) {
    // final server = AppServicesScope.of(context).server;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: AppSpacings.edgeInsetsRegular,
          child: Column(
            spacing: AppSpacings.paddingMedium,
            children: [
              _topRow(),
              Expanded(
                // child: ListenableBuilder(
                //   listenable: server,
                //   builder: (context, _) => server.isConnected
                //       ? const LayoutSelectionSection()
                //       : const ClientDiscoverySection(),
                // ),
                child: const LayoutSelectionSection(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
