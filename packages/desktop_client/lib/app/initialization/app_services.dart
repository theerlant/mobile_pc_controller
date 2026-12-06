import 'dart:io';

import 'package:desktop_client/app/initialization/network_initializer.dart';
import 'package:desktop_client/app/initialization/vigem_initializer.dart';
import 'package:desktop_client/app/initialization/vjoy_initializer.dart';
import 'package:desktop_client/services/client.dart';
import 'package:desktop_client/services/controller_service.dart';
import 'package:desktop_client/services/virtual_controller_output.dart';
import 'package:flutter/foundation.dart';

/// Owns the startup services and runs their initialization in order.
///
/// A [ChangeNotifier], so the startup screen can follow each step: listeners
/// are notified when initialization starts, whenever a service begins or
/// finishes, and when the whole run is over.
final class AppServices extends ChangeNotifier {
  AppServices({
    this.deviceName = 'This Super PC',
    this.minimumStepDuration = const Duration(milliseconds: 600),
    VirtualControllerOutput? output,
  }) : output = output ?? VirtualControllerOutput() {
    viGem = ViGemInitializer(this.output);
    vJoy = VjoyInitializer(this.output);
    network = NetworkInitializer(this.output, deviceName: deviceName);
  }

  final String deviceName;

  /// Minimum time each initialization step is allowed to take.
  ///
  /// Most steps complete instantly, which would make the startup screen flash
  /// each row from pending straight to finished. Holding every step for at
  /// least this long keeps the progress readable. Set to [Duration.zero] to
  /// initialize as fast as possible (e.g. in tests).
  final Duration minimumStepDuration;

  final VirtualControllerOutput output;

  late final ViGemInitializer viGem;
  late final VjoyInitializer vJoy;
  late final NetworkInitializer network;

  bool _initializing = false;
  bool _disposed = false;

  Client? get client => network.client;
  ControllerService? get controller => network.controller;
  List<NetworkInterface> get networks => network.interfaces;

  bool get isReady => viGem.isReady && vJoy.isReady && network.isReady;
  bool get isInitializing => _initializing;
  bool get isDisposed => _disposed;

  /// Initializes every service in order, stopping at the first failure.
  Future<bool> initialize() async {
    if (_initializing || _disposed) return false;

    _initializing = true;
    _notify();
    try {
      if (!await _step(viGem.initialize)) return false;
      if (!await _step(vJoy.initialize)) return false;
      if (!await _step(network.initialize)) return false;
      return true;
    } finally {
      _initializing = false;
      _notify();
    }
  }

  /// Runs one initialization step and notifies before and after it, so the UI
  /// can show the service as loading while the step is in flight.
  ///
  /// The step is held for at least [minimumStepDuration] so fast services
  /// still visibly pass through their loading state.
  Future<bool> _step(Future<bool> Function() initialize) async {
    final stopwatch = Stopwatch()..start();

    // Calling initialize() flips the service to its "initializing" status
    // synchronously, before the first await.
    final result = initialize();
    _notify();

    final succeeded = await result;

    final remaining = minimumStepDuration - stopwatch.elapsed;
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
    }

    // The app may have been closed while the step was running.
    if (_disposed) return false;

    _notify();
    return succeeded;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Releases every service. Safe to call more than once.
  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;

    await network.dispose();
    await viGem.dispose();
    await vJoy.dispose();
    output.dispose();

    super.dispose();
  }
}
