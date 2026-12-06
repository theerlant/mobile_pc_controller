import 'package:desktop_client/services/vigem/vigem.dart';
import 'package:desktop_client/services/virtual_controller_output.dart';
import 'package:flutter/foundation.dart';

enum ViGemStatus { pending, initializing, success, failed }

/// Initializes the ViGEmBus driver and creates the XInput gamepad.
final class ViGemInitializer {
  ViGemInitializer(this._output);

  final VirtualControllerOutput _output;

  ViGEm? _service;
  ViGemStatus _status = ViGemStatus.pending;
  Object? _error;

  ViGEm? get service => _service;
  ViGemStatus get status => _status;
  Object? get error => _error;
  bool get isReady => _status == ViGemStatus.success;

  /// Initialize ViGEmBus, then create an XInput gamepad.
  Future<bool> initialize() async {
    if (isReady) return true;

    _status = ViGemStatus.initializing;
    _error = null;

    try {
      final service = ViGEm();
      _service = service;

      _output.attachViGEm(
        service.createPad(autoConnect: true, autoUpdate: false),
      );

      _status = ViGemStatus.success;
      return true;
    } catch (error, stackTrace) {
      debugPrint('ViGEm initialization failed: $error\n$stackTrace');
      _error = error;

      await dispose();

      _status = ViGemStatus.failed;
      return false;
    }
  }

  /// Disconnect the XInput gamepad and clean up the driver client.
  Future<void> dispose() async {
    _output.detachViGEm();

    final service = _service;
    _service = null;

    try {
      service?.dispose();
    } catch (_) {}

    _status = ViGemStatus.pending;
  }
}
