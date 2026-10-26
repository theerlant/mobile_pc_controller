import 'dart:ui';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/src/xinput_buttons_bitmask.dart';
import 'package:core/controller_state/utils/map_normalized_extensions.dart';

const xinputThumbMin = -32768;
const xinputThumbMax = 32767;

const xinputTriggerMin = 0;
const xinputTriggerMax = 255;

extension ControllerStateStaticHelper on ControllerState {
  bool _getXinputButton(int mask) => (xinputState.buttons & mask) != 0;

  // === Buttons Mask ====
  bool get xinputDpadUp => _getXinputButton(xinputDpadUpMask);
  bool get xinputDpadDown => _getXinputButton(xinputDpadDownMask);
  bool get xinputDpadLeft => _getXinputButton(xinputDpadLeftMask);
  bool get xinputDpadRight => _getXinputButton(xinputDpadRightMask);
  bool get xinputStart => _getXinputButton(xinputStartMask);
  bool get xinputBack => _getXinputButton(xinputBackMask);
  bool get xinputLThumb => _getXinputButton(xinputLeftThumbMask);
  bool get xinputRThumb => _getXinputButton(xinputRightThumbMask);
  bool get xinputLeftShoulder => _getXinputButton(xinputLeftShoulderMask);
  bool get xinputRightShoulder => _getXinputButton(xinputRightShoulderMask);
  bool get xinputGuide => _getXinputButton(xinputGuideMask);
  bool get xinputA => _getXinputButton(xinputAMask);
  bool get xinputB => _getXinputButton(xinputBMask);
  bool get xinputX => _getXinputButton(xinputXMask);
  bool get xinputY => _getXinputButton(xinputYMask);

  // ==== Triggers ====
  int _getXinputTrigger(double normalized) {
    return normalized.mapNormalized(xinputTriggerMax);
  }

  /// Normalized (0 to 1) value of left trigger on the XInput device
  double get xinputLeftTriggerNormalized => xinputState.leftTrigger;

  /// Normalized (0 to 1) value of right trigger on the XInput device
  double get xinputRightTriggerNormalized => xinputState.rightTrigger;

  /// Raw value (0 to 255) of the left trigger on the XInput device
  int get xinputLeftTrigger => _getXinputTrigger(xinputState.leftTrigger);

  /// Raw value (0 to 255) of the right trigger on the XInput device
  int get xinputRightTrigger => _getXinputTrigger(xinputState.rightTrigger);

  // ==== Thumbs ====
  int _getXinputThumbSingle(double value) =>
      value.mapBipolarNormalized(xinputThumbMin, xinputThumbMax);

  /// Bipolar normalized (-1 to 1) value of left thumb on the XInput device
  Offset get xinputLeftThumbNormalized =>
      Offset(xinputState.leftThumbX, xinputState.leftThumbY);

  /// Bipolar normalized (-1 to 1) value of right thumb on the XInput device
  Offset get xinputRightThumbNormalized =>
      Offset(xinputState.rightThumbX, xinputState.rightThumbY);

  /// Raw value (-32768 to 32767) of the horizontal left thumb axis on the XInput device
  /// where value of `0` represents center.
  int get xinputLeftThumbX => _getXinputThumbSingle(xinputState.leftThumbX);

  /// Raw value (-32768 to 32767) of the vertical left thumb axis on the XInput device
  /// where value of `0` represents center.
  int get xinputLeftThumbY => _getXinputThumbSingle(xinputState.leftThumbY);

  /// Raw value (-32768 to 32767) of the horizontal right thumb axis on the XInput device
  /// where value of `0` represents center.
  int get xinputRightThumbX => _getXinputThumbSingle(xinputState.rightThumbX);

  /// Raw value (-32768 to 32767) of the vertical right thumb axis on the XInput device
  /// where value of `0` represents center.
  int get xinputRightThumbY => _getXinputThumbSingle(xinputState.rightThumbY);
}
