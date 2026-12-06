import 'dart:async';

import 'package:desktop_client/app/app_window.dart';
import 'package:desktop_client/app/initialization/app_services.dart';
import 'package:desktop_client/app/main_window.dart';
import 'package:desktop_client/screens/startup_screen/startup_screen.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';
import 'package:window_manager/window_manager.dart';

class AppHost extends StatefulWidget {
  const new({super.key});

  @override
  State<AppHost> createState() => _AppHostState();
}

class _AppHostState extends State<AppHost> with WindowListener {
  static const String _deviceName = 'This Super PC';

  static const WindowOptions _windowOptions = WindowOptions(
    minimumSize: Size(800, 600),
    size: Size(900, 700),
    center: true,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden,
  );

  final AppServices _services = AppServices(deviceName: _deviceName);

  bool _closing = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    try {
      await _prepareWindow();
    } catch (error, stackTrace) {
      debugPrint('Failed to prepare the window: $error\n$stackTrace');
    }

    if (!mounted) return;
    await _services.initialize();
    if (mounted) setState(() {});
  }

  Future<void> _prepareWindow() async {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(_windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
    await windowManager.setPreventClose(true);
  }

  @override
  void onWindowClose() {
    unawaited(_handleWindowClose());
  }

  Future<void> _handleWindowClose() async {
    if (_closing) return;
    _closing = true;

    await _services.dispose();
    windowManager.removeListener(this);

    try {
      await windowManager.setPreventClose(false);
      await windowManager.destroy();
    } catch (error) {
      debugPrint('Failed to close the window: $error');
    }
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    unawaited(_services.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _services,
      builder: (context, _) {
        return MaterialApp(
          themeMode: ThemeMode.dark,
          darkTheme: AppTheme.darkTheme,
          home: _services.isReady ? _buildMainWindow() : _buildLoadingWindow(),
        );
      },
    );
  }

  Widget _buildMainWindow() {
    final client = _services.client;
    final controller = _services.controller;

    if (client == null || controller == null) {
      return _buildLoadingWindow();
    }

    return MainShell(
      client: client,
      controller: controller,
      connectedInterfaces: _services.networks,
    );
  }

  Widget _buildLoadingWindow() {
    return AppWindow(child: StartupScreen(services: _services));
  }
}
