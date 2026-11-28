import 'dart:async';
import 'dart:io';

import 'package:core/controller_state/controller_state.dart';
import 'package:desktop_client/app/main_window.dart';
import 'package:desktop_client/app/startup_window.dart';
import 'package:desktop_client/services/client.dart';
import 'package:desktop_client/services/controller_service.dart';
import 'package:desktop_client/services/vigem/vigem.dart';
import 'package:desktop_client/services/vjoy/vjoy.dart' as vjoy;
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
  static const int _vJoyDeviceId = 1;

  static const WindowOptions _windowOptions = WindowOptions(
    minimumSize: Size(800, 600),
    size: Size(900, 700),
    center: true,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden,
  );

  // ==== Each services' state to show on the startup window ====
  ServiceState _viGemState = .pending;
  ServiceState _vJoyState = .pending;
  ServiceState _networkState = .pending;

  // ==== Exception object to show messages if any ====
  Object? _viGemError;
  Object? _vJoyError;
  Object? _networkError;

  // ==== Services object to be passed on whatever requires it ====
  Client? _client;
  ControllerService? _controller;
  List<NetworkInterface> _networks = [];

  ViGEm? _viGem;
  ViGEmPad? _viGemPad;

  vjoy.VjoyDevice? _vJoyDevice;

  bool _starting = false;
  bool _ready = false;
  bool _cleanedUp = false;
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
    await _startServices();
  }

  Future<void> _prepareWindow() async {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(_windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
    await windowManager.setPreventClose(true);
  }

  Future<void> _startServices() async {
    if (_starting || _cleanedUp) return;

    _starting = true;
    if (mounted) setState(() {});

    try {
      if (_viGemState != ServiceState.success && !await _initializeViGem()) {
        return;
      }
      if (_vJoyState != ServiceState.success && !await _initializevJoy()) {
        return;
      }
      if (_networkState != ServiceState.success &&
          !await _initializeNetworking()) {
        return;
      }

      if (mounted) {
        setState(() {
          _ready = true;
        });
      }
    } finally {
      _starting = false;
      if (mounted) setState(() {});
    }
  }

  /// Initialize viGemBus driver, then create a xinput gamepad.
  Future<bool> _initializeViGem() async {
    if (_viGemState == ServiceState.success) return true;

    if (mounted) {
      setState(() {
        _viGemState = ServiceState.initializing;
        _viGemError = null;
      });
    }

    try {
      _viGem = ViGEm();
      _viGemPad = _viGem!.createPad(autoConnect: true, autoUpdate: false);

      if (mounted) {
        setState(() {
          _viGemState = ServiceState.success;
        });
      }
      return true;
    } catch (error, stackTrace) {
      debugPrint('ViGEm initialization failed: $error\n$stackTrace');
      await _cleanupViGem();

      if (mounted) {
        setState(() {
          _viGemState = ServiceState.failed;
          _viGemError = error;
        });
      }
      return false;
    }
  }

  /// Disconnect xinput gamepad, driver cleanup.
  Future<void> _cleanupViGem() async {
    final pad = _viGemPad;
    _viGemPad = null;

    if (pad != null) {
      try {
        pad.reset();
        pad.update();
      } catch (_) {}
      try {
        pad.dispose();
      } catch (_) {}
    }

    final service = _viGem;
    _viGem = null;

    try {
      service?.dispose();
    } catch (_) {}
  }

  /// Establish connection to the driver, enables the service (if disabled),
  /// create a generic gamepad.
  Future<bool> _initializevJoy() async {
    if (_vJoyState == ServiceState.success) return true;

    if (mounted) {
      setState(() {
        _vJoyState = ServiceState.initializing;
        _vJoyError = null;
      });
    }

    try {
      final service = vjoy.Vjoy.fromRegistry();

      if (!service.isEnabled) {
        final launched = await service.enableDriver(asAdmin: true);
        if (!launched) {
          throw const vjoy.VjoyConfigException(
            'vJoy driver could not be enabled. The UAC prompt may have been cancelled.',
          );
        }

        await _waitFor(
          () => service.isEnabled,
          description: 'vJoy driver did not become enabled',
        );
      }

      final existingIds = service.getExistingDeviceIds();
      final deviceId = existingIds.isEmpty ? _vJoyDeviceId : existingIds.first;

      if (existingIds.isEmpty) {
        final configured = await service.configureDevice(
          deviceId,
          axes: vjoy.Axis.values
              .where((axis) => axis != vjoy.Axis.UNKN)
              .toList(),
          numButtons: 16,
          asAdmin: true,
        );
        if (!configured) {
          throw vjoy.VjoyConfigException(
            'vJoy device $deviceId could not be configured.',
          );
        }

        await _waitFor(
          () => service.getExistingDeviceIds().contains(deviceId),
          description: 'vJoy device $deviceId was not created',
        );
      }

      _vJoyDevice = service.acquireDevice(deviceId);

      if (mounted) {
        setState(() {
          _vJoyState = ServiceState.success;
        });
      }
      return true;
    } catch (error, stackTrace) {
      debugPrint('vJoy initialization failed: $error\n$stackTrace');
      await _cleanupvJoy();

      if (mounted) {
        setState(() {
          _vJoyState = ServiceState.failed;
          _vJoyError = error;
        });
      }
      return false;
    }
  }

  Future<void> _waitFor(
    bool Function() condition, {
    required String description,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) {
        throw vjoy.VjoyConfigException(description);
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  /// reset created gamepad, disconnect from the driver (ignore service).
  Future<void> _cleanupvJoy() async {
    final device = _vJoyDevice;
    _vJoyDevice = null;

    if (device != null) {
      try {
        device.reset();
      } catch (_) {}
      try {
        device.relinquish();
      } catch (_) {}
    }
  }

  Future<bool> _initializeNetworking() async {
    if (_networkState == ServiceState.success) return true;

    if (mounted) {
      setState(() {
        _networkState = ServiceState.initializing;
        _networkError = null;
      });
    }

    try {
      _client = await Client.create(deviceName: _deviceName);
      _controller = ControllerService(_client!)..start();
      _controller!.onState = _applyControllerState;
      _client!.onDisconnected = (_) => _resetOutputs();
      _client!.startBroadcasting();
      _networks = await NetworkInterface.list(includeLoopback: false);

      if (mounted) {
        setState(() {
          _networkState = ServiceState.success;
        });
      }
      return true;
    } catch (error, stackTrace) {
      debugPrint('Networking initialization failed: $error\n$stackTrace');
      await _cleanupNetworking();

      if (mounted) {
        setState(() {
          _networkState = ServiceState.failed;
          _networkError = error;
        });
      }
      return false;
    }
  }

  Future<void> _cleanupNetworking() async {
    final controller = _controller;
    _controller = null;

    try {
      controller?.dispose();
    } catch (_) {}

    final client = _client;
    _client = null;

    try {
      client?.stopBroadcasting();
    } catch (_) {}
    try {
      client?.dispose();
    } catch (_) {}

    _networks = [];
  }

  void _applyControllerState(ControllerState state) {
    final xinput = state.xinputState;

    final pad = _viGemPad;
    if (pad != null) {
      try {
        pad.setButtons(xinput.buttons);
        pad.setLeftThumbNormalized(xinput.leftThumbX, xinput.leftThumbY);
        pad.setRightThumbNormalized(xinput.rightThumbX, xinput.rightThumbY);
        pad.setTriggersNormalized(xinput.leftTrigger, xinput.rightTrigger);
        pad.update();
      } catch (error) {
        debugPrint('ViGEm output failed: $error');
      }
    }

    final device = _vJoyDevice;
    if (device != null) {
      try {
        if (device.hasAxis(vjoy.Axis.X)) {
          device.setAxisNormalized(vjoy.Axis.X, xinput.leftThumbX);
        }
        if (device.hasAxis(vjoy.Axis.Y)) {
          device.setAxisNormalized(vjoy.Axis.Y, xinput.leftThumbY);
        }
        if (device.hasAxis(vjoy.Axis.Z)) {
          device.setAxisNormalized(vjoy.Axis.Z, xinput.rightThumbX);
        }
        if (device.hasAxis(vjoy.Axis.RX)) {
          device.setAxisNormalized(vjoy.Axis.RX, xinput.rightThumbY);
        }
        if (device.hasAxis(vjoy.Axis.RY)) {
          device.setAxisNormalized(
            vjoy.Axis.RY,
            xinput.leftTrigger,
            bipolar: false,
          );
        }
        if (device.hasAxis(vjoy.Axis.RZ)) {
          device.setAxisNormalized(
            vjoy.Axis.RZ,
            xinput.rightTrigger,
            bipolar: false,
          );
        }

        final buttonCount = device.buttonCount;
        for (var index = 0; index < buttonCount && index < 16; index++) {
          device.setButton(index + 1, (xinput.buttons & (1 << index)) != 0);
        }
      } catch (error) {
        debugPrint('vJoy output failed: $error');
      }
    }
  }

  void _resetOutputs() {
    final pad = _viGemPad;
    if (pad != null) {
      try {
        pad.reset();
        pad.update();
      } catch (error) {
        debugPrint('ViGEm reset failed: $error');
      }
    }

    final device = _vJoyDevice;
    if (device != null) {
      try {
        device.reset();
      } catch (error) {
        debugPrint('vJoy reset failed: $error');
      }
    }
  }

  Future<void> _cleanupAll() async {
    if (_cleanedUp) return;
    _cleanedUp = true;

    await _cleanupNetworking();
    await _cleanupViGem();
    await _cleanupvJoy();
  }

  @override
  void onWindowClose() {
    unawaited(_handleWindowClose());
  }

  Future<void> _handleWindowClose() async {
    if (_closing) return;
    _closing = true;

    await _cleanupAll();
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
    unawaited(_cleanupAll());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      themeMode: ThemeMode.dark,
      darkTheme: AppTheme.darkTheme,
      home: _ready ? _buildMainWindow() : _buildStartupWindow(),
    );
  }

  Widget _buildMainWindow() {
    final client = _client;
    final controller = _controller;

    if (client == null || controller == null) {
      return _buildStartupWindow();
    }

    return MainWindow(
      client: client,
      controller: controller,
      connectedInterfaces: _networks,
    );
  }

  Widget _buildStartupWindow() {
    return StartupWindow(
      viGemState: _viGemState,
      vJoyState: _vJoyState,
      networkState: _networkState,
      viGemError: _viGemError,
      vJoyError: _vJoyError,
      networkError: _networkError,
      onRetry: _starting ? null : _startServices,
    );
  }
}
