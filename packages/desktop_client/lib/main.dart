import 'dart:io';

import 'package:desktop_client/components/populated_snackbars.dart';
import 'package:desktop_client/components/window_shell.dart';
import 'package:desktop_client/components/window_titlebar.dart';
import 'package:desktop_client/services/client.dart';
import 'package:desktop_client/services/controller_service.dart';
import 'package:ui/ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'screens/main_screen/main_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await windowManager.ensureInitialized();

  final client = await Client.create(deviceName: "This Super PC");
  final controller = ControllerService(client)..start();
  client.startBroadcasting();

  final networks = await NetworkInterface.list(includeLoopback: false);

  final options = WindowOptions(
    minimumSize: Size(800, 600),
    size: Size(900, 700),
    center: true,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden,
  );
  windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  runApp(
    AppRootProvider(
      client: client,
      controller: controller,
      connectedInterfaces: networks,
      child: AppRoot(),
    ),
  );
}

class AppRootProvider extends InheritedWidget {
  // Global instance of [Client]
  final Client client;

  // Applies inbound input to shared controller state
  final ControllerService controller;

  // Connected networks' IP Address enumeration
  final List<NetworkInterface> connectedInterfaces;

  const AppRootProvider({
    super.key,
    required this.client,
    required this.controller,
    required this.connectedInterfaces,
    required super.child,
  });

  static AppRootProvider? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppRootProvider>();
  }

  @override
  bool updateShouldNotify(AppRootProvider oldWidget) {
    return client != oldWidget.client ||
        controller != oldWidget.controller ||
        !listEquals(connectedInterfaces, oldWidget.connectedInterfaces);
  }
}

class AppRoot extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      themeMode: ThemeMode.dark,
      darkTheme: AppTheme.darkTheme,
      home: Scaffold(
        appBar: WindowTitlebar(),
        body: WindowShell(
          child: Stack(
            children: [
              const PopulatedSnackbars(),
              Positioned.fill(child: MainScreen()),
            ],
          ),
        ),
      ),
    );
  }
}
