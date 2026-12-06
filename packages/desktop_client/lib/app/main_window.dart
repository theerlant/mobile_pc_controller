import 'dart:io';

import 'package:desktop_client/app/app_window.dart';
import 'package:desktop_client/components/populated_snackbars.dart';
import 'package:desktop_client/components/sidebar.dart';
import 'package:desktop_client/screens/main_screen/main_screen.dart';
import 'package:desktop_client/services/client.dart';
import 'package:desktop_client/services/controller_service.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

import 'app_root_provider.dart';

/// Main window shell: sidebar navigation plus the main screen content.
class MainShell extends StatelessWidget {
  const MainShell({
    super.key,
    required this.client,
    required this.controller,
    required this.connectedInterfaces,
  });

  // Global instance of [Client]
  final Client client;

  // Applies inbound input to shared controller state
  final ControllerService controller;

  // Connected networks' IP Address enumeration
  final List<NetworkInterface> connectedInterfaces;

  @override
  Widget build(BuildContext context) {
    return AppRootProvider(
      client: client,
      controller: controller,
      connectedInterfaces: connectedInterfaces,
      child: AppWindow(
        child: Row(
          children: [
            SizedBox(width: 120.0, child: Sidebar(flex: 1)),
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                height: double.infinity,
                decoration: AppBorders.cardSurface.copyWith(
                  color: AppColors.background,
                  borderRadius: BorderRadius.only(
                    topLeft: AppBorders.radiusLarge.topLeft,
                  ),
                  border: BoxBorder.fromLTRB(
                    top: AppBorders.cardBorderSide,
                    left: AppBorders.cardBorderSide,
                  ),
                ),
                child: Stack(
                  children: [
                    const PopulatedSnackbars(),
                    const Positioned.fill(child: MainScreen()),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
