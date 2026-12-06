import 'package:core/controller_state/controller_state.dart';
import 'package:desktop_client/services/vigem/vigem.dart';
import 'package:desktop_client/services/vjoy/vjoy.dart' as vjoy;
import 'package:flutter/foundation.dart';

/// Fans shared controller state out to the virtual output backends.
///
/// Owns the attached [ViGEmPad] and [vjoy.VjoyDevice] while they are active, so
/// the controller-to-device mapping does not live in the window host.
class VirtualControllerOutput {
  ViGEmPad? _viGemPad;
  vjoy.VjoyDevice? _vJoyDevice;

  /// Attaches [pad] and takes ownership of it.
  void attachViGEm(ViGEmPad pad) {
    assert(_viGemPad == null, 'A ViGEm pad is already attached.');
    _viGemPad = pad;
  }

  /// Attaches [device] and takes ownership of it.
  void attachVJoy(vjoy.VjoyDevice device) {
    assert(_vJoyDevice == null, 'A vJoy device is already attached.');
    _vJoyDevice = device;
  }

  /// Pushes [state] to every attached backend.
  void apply(ControllerState state) {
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

  /// Returns every attached backend to its neutral state.
  void reset() {
    final pad = _viGemPad;
    if (pad != null) _resetViGEm(pad);

    final device = _vJoyDevice;
    if (device != null) _resetVJoy(device);
  }

  /// Resets and disposes the attached ViGEm pad.
  void detachViGEm() {
    final pad = _viGemPad;
    _viGemPad = null;
    if (pad == null) return;

    _resetViGEm(pad);
    try {
      pad.dispose();
    } catch (_) {}
  }

  /// Resets and relinquishes the attached vJoy device.
  void detachVJoy() {
    final device = _vJoyDevice;
    _vJoyDevice = null;
    if (device == null) return;

    _resetVJoy(device);
    try {
      device.relinquish();
    } catch (_) {}
  }

  /// Detaches both backends.
  void dispose() {
    detachViGEm();
    detachVJoy();
  }

  void _resetViGEm(ViGEmPad pad) {
    try {
      pad.reset();
      pad.update();
    } catch (error) {
      debugPrint('ViGEm reset failed: $error');
    }
  }

  void _resetVJoy(vjoy.VjoyDevice device) {
    try {
      device.reset();
    } catch (error) {
      debugPrint('vJoy reset failed: $error');
    }
  }
}
