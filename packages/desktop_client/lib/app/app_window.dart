import 'dart:async';

import 'package:desktop_client/components/window_titlebar.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';
import 'package:window_manager/window_manager.dart';

/// Base application window.
///
/// Provides the custom title bar without any sidebar; shells are responsible
/// for laying out their own content.
class AppWindow extends StatefulWidget {
  const AppWindow({super.key, required this.child});

  final Widget child;

  @override
  State<AppWindow> createState() => _AppWindowState();
}

class _AppWindowState extends State<AppWindow> with WindowListener {
  bool _closing = false;

  static const WindowOptions _windowOptions = WindowOptions(
    minimumSize: Size(900, 600),
    size: Size(900, 700),
    center: true,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden,
  );

  Future<void> _prepareWindow() async {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(_windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
    await windowManager.setPreventClose(true);
  }

  Future<void> _handleWindowClose() async {
    if (_closing) return;
    _closing = true;

    windowManager.removeListener(this);

    try {
      await windowManager.setPreventClose(false);
      await windowManager.destroy();
    } catch (error) {
      debugPrint('Failed to close the window: $error');
    }
  }

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    unawaited(_prepareWindow());
  }

  @override
  void onWindowClose() {
    unawaited(_handleWindowClose());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(appBar: const WindowTitlebar(), body: widget.child),
    );
  }
}
