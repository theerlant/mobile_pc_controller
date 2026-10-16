import 'package:desktop_client/main.dart';
import 'package:desktop_client/screens/main_screen/components/network_interfaces.dart';
import 'package:desktop_client/screens/main_screen/components/port_configurator.dart';
import 'package:desktop_client/screens/main_screen/connection_section/connection_section.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

import 'device_name_section.dart';

class MainScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = AppRootProvider.of(context);

    if (provider == null) {
      return const Center(
        child: Text(
          "AppRootProvider not found! Try restarting the app.",
          style: AppTextStyles.error,
        ),
      );
    }

    return Padding(
      padding: AppSpacings.edgeInsetsLarge,
      child: Column(
        spacing: AppSpacings.paddingLarge,
        children: [
            /// Device name and editor
            DeviceName(),

            /// IP Address and port
            Expanded(
              child: AppCard(
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Padding(
                        padding: AppSpacings.edgeInsetsLarge,
                        child: NetworkInterfaceList(
                          interfaces: provider.connectedInterfaces,
                        ),
                      ),
                    ),
                    AppDividers.vertical,

                    /// Port Card
                    Flexible(
                      child: Padding(
                        padding: AppSpacings.edgeInsetsLarge,
                        child: PortConfigurator(),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            /// Bottom card (connection)
            const ConnectionSection(),
          ],
        ),
      );
  }
}
