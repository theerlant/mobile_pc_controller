import 'dart:io';

import 'package:desktop_client/services/client.dart';
import 'package:desktop_client/services/controller_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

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
