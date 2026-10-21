import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/controller_state_xinput_helper.dart';
import 'package:core/controller_state/src/xinput_buttons_bitmask.dart';
import 'package:core/controller_state/utils/set_bitflag.dart';
import 'package:flutter/foundation.dart';

class ControllerStateNotifier extends ChangeNotifier {
  ControllerState _state = ControllerState.neutral;

  ControllerState get state => _state;

  /// Replace the whole state at once (e.g. from an incoming [DataPacket]).
  /// No-op when [newState] equals the current state.
  void replaceState(ControllerState newState) {
    if (_state == newState) return;
    _state = newState;
    notifyListeners();
  }

  /// Set a single Generic Input Buttons on [index] with [state].
  void setGenericButton(int index, bool state) {
    RangeError.checkValueInInterval(index, 0, 31);

    final currentState = _state.genericState;

    final (newButtons, changed) = setBitFlag(
      currentState.buttons,
      index,
      state,
    );

    if (!changed) return;

    _state = _state.copyWith(
      genericState: currentState.copyWith(buttons: newButtons),
    );
    notifyListeners();
  }

  /// Set all 6-axis on Generic Input. Provides value to the target axis.
  /// Ommited parameters will not be updated.
  void setGenericAxisNormalized({
    double? x,
    double? y,
    double? z,
    double? rx,
    double? ry,
    double? rz,
  }) {
    if (x == null &&
        y == null &&
        z == null &&
        rx == null &&
        ry == null &&
        rz == null) {
      return;
    }

    _state = _state.copyWith(
      genericState: _state.genericState.copyWith(
        x: x,
        y: y,
        z: z,
        rx: rx,
        ry: ry,
        rz: rz,
      ),
    );
    notifyListeners();
  }

  /// Set Generic Input DPad (or PovHat) by [centidegrees].
  /// Only Continuous value accepted with range from -1 to 35999.
  /// Provided value will be clamped to the accepted range.
  ///
  /// `-1` indicates center, otherwise represent degree angle * 100.
  void setGenericDpad(int centidegrees) {
    centidegrees = centidegrees.clamp(-1, 35999);

    if (_state.genericState.dpad == centidegrees) return;

    _state = _state.copyWith(
      genericState: _state.genericState.copyWith(dpad: centidegrees),
    );
    notifyListeners();
  }

  /// Set XInput DPad by providing states for all 4 directions.
  ///
  /// A value of all `false` indicates center.
  /// Diagonal value is allowed by setting two non-opposite direction to `true`.
  /// Setting two opposite direction (e.g. up & down) to true results in
  /// undefined behavior.
  void setXInputDpad(bool up, bool right, bool down, bool left) {
    if (_state.xinputDpadUp == up &&
        _state.xinputDpadRight == right &&
        _state.xinputDpadDown == down &&
        _state.xinputDpadLeft == left) {
      return;
    }

    int newButtons = _state.xinputState.buttons;

    (newButtons, _) = setBitMask(newButtons, xinputDpadUpMask, up);
    (newButtons, _) = setBitMask(newButtons, xinputDpadRightMask, right);
    (newButtons, _) = setBitMask(newButtons, xinputDpadDownMask, down);
    (newButtons, _) = setBitMask(newButtons, xinputDpadLeftMask, left);

    _state = _state.copyWith(
      xinputState: _state.xinputState.copyWith(buttons: newButtons),
    );
    notifyListeners();
  }

  /// Set XInput Left Thumbstick with bipolar normalized [x] and [y].
  /// Provided values clamped automatically.
  void setXInputLeftThumb(double x, double y) {
    x = x.clamp(-1, 1);
    y = y.clamp(-1, 1);

    if (_state.xinputState.leftThumbX == x &&
        _state.xinputState.leftThumbY == y) {
      return;
    }

    _state = _state.copyWith(
      xinputState: _state.xinputState.copyWith(leftThumbX: x, leftThumbY: y),
    );
    notifyListeners();
  }

  /// Set XInput Right Thumbstick with bipolar normalized [x] and [y].
  /// Provided values clamped automatically.
  void setXInputRightThumb(double x, double y) {
    x = x.clamp(-1, 1);
    y = y.clamp(-1, 1);

    if (_state.xinputState.rightThumbX == x &&
        _state.xinputState.rightThumbY == y) {
      return;
    }

    _state = _state.copyWith(
      xinputState: _state.xinputState.copyWith(rightThumbX: x, rightThumbY: y),
    );
    notifyListeners();
  }

  /// Set XInput Left Trigger with normalized [value].
  /// Provided values clamped automatically.
  void setXInputLeftTrigger(double value) {
    value = value.clamp(0, 1);

    if (_state.xinputLeftTriggerNormalized == value) return;

    _state = _state.copyWith(
      xinputState: _state.xinputState.copyWith(leftTrigger: value),
    );
    notifyListeners();
  }

  /// Set XInput Right Trigger with normalized [value].
  /// Provided values clamped automatically.
  void setXInputRightTrigger(double value) {
    value = value.clamp(0, 1);

    if (_state.xinputRightTriggerNormalized == value) return;

    _state = _state.copyWith(
      xinputState: _state.xinputState.copyWith(rightTrigger: value),
    );
    notifyListeners();
  }

  /// Helper methods that automatically changes a single XInput button.
  void _setXInputButton(int mask, bool state) {
    var (newButtons, changed) = setBitMask(
      _state.xinputState.buttons,
      mask,
      state,
    );

    if (!changed) return;

    _state = _state.copyWith(
      xinputState: _state.xinputState.copyWith(buttons: newButtons),
    );
    notifyListeners();
  }

  void setXInputLeftShoulder(bool state) =>
      _setXInputButton(xinputLeftShoulderMask, state);

  void setXInputRightShoulder(bool state) =>
      _setXInputButton(xinputRightShoulderMask, state);

  void setXInputStart(bool state) => _setXInputButton(xinputStartMask, state);
  void setXInputBack(bool state) => _setXInputButton(xinputBackMask, state);
  void setXInputA(bool state) => _setXInputButton(xinputAMask, state);
  void setXInputB(bool state) => _setXInputButton(xinputBMask, state);
  void setXInputX(bool state) => _setXInputButton(xinputXMask, state);
  void setXInputY(bool state) => _setXInputButton(xinputYMask, state);

  void setXInputGuide(bool state) => _setXInputButton(xinputGuideMask, state);
}
