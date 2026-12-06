import 'package:desktop_client/services/virtual_controller_output.dart';
import 'package:desktop_client/services/vjoy/vjoy.dart' as vjoy;
import 'package:flutter/foundation.dart';

enum VjoyStatus { pending, initializing, success, failed }

/// Connects to the vJoy driver, enables it when necessary, and acquires the
/// virtual gamepad used for output.
final class VjoyInitializer {
  VjoyInitializer(this._output);

  static const int _defaultDeviceId = 1;

  final VirtualControllerOutput _output;

  vjoy.Vjoy? _service;
  VjoyStatus _status = VjoyStatus.pending;
  Object? _error;

  vjoy.Vjoy? get service => _service;
  VjoyStatus get status => _status;
  Object? get error => _error;
  bool get isReady => _status == VjoyStatus.success;

  /// Establish a connection to the driver, enable it if disabled, and create
  /// a generic gamepad.
  Future<bool> initialize() async {
    if (isReady) return true;

    _status = VjoyStatus.initializing;
    _error = null;

    try {
      final service = vjoy.Vjoy.fromRegistry();
      _service = service;

      if (!service.isEnabled) {
        final launched = await service.enableDriver(asAdmin: true);
        if (!launched) {
          throw const vjoy.VjoyConfigException(
            'vJoy driver could not be enabled. The UAC prompt may have been cancelled.',
          );
        }

        await service.waitForEnabled();
      }

      final existingIds = service.getExistingDeviceIds();
      final deviceId = existingIds.isEmpty
          ? _defaultDeviceId
          : existingIds.first;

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

        await service.waitForDevice(deviceId);
      }

      _output.attachVJoy(service.acquireDevice(deviceId));

      _status = VjoyStatus.success;
      return true;
    } catch (error, stackTrace) {
      debugPrint('vJoy initialization failed: $error\n$stackTrace');
      _error = error;

      await dispose();

      _status = VjoyStatus.failed;
      return false;
    }
  }

  /// Reset the created gamepad and disconnect it from the driver.
  Future<void> dispose() async {
    _output.detachVJoy();
    _service = null;
    _status = VjoyStatus.pending;
  }
}
