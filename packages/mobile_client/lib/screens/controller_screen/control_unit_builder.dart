import 'dart:math' as math;

import 'package:core/controller_state/control_target.dart';
import 'package:core/controller_state/control_target_binding.dart';
import 'package:core/controller_state/controller_state_notifier.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_client/components/control_icon_data.dart';
import 'package:mobile_client/domain/layouts/entities/control_unit.dart';
import 'package:mobile_client/screens/controller_screen/controls/button_control.dart';
import 'package:mobile_client/screens/controller_screen/controls/button_group_control.dart';
import 'package:mobile_client/screens/controller_screen/controls/dpad_control.dart';
import 'package:mobile_client/screens/controller_screen/controls/steer_control.dart';
import 'package:mobile_client/screens/controller_screen/controls/thumbstick_control.dart';
import 'package:ui/ui.dart';

/// Smallest rendered control edge, in logical pixels.
///
/// Keeps touch targets usable on small phones where `dimension` alone would
/// produce a control too small to hit reliably.
const double _minControlSize = 64.0;

/// Largest rendered control edge, in logical pixels.
///
/// `dimension` is relative to the screen, so on a tablet a "small" fraction
/// still becomes a huge control. Capping the rendered size keeps the pad
/// ergonomic instead of letting it grow with the screen.
const double _maxControlSize = 128.0;

/// Builds the interactive widget for [unit], or `null` when this file does not
/// implement that control kind yet.
///
/// Each unit's typed targets decide which controller state field receives the
/// input; [ControlTargetBinding] performs that mapping.
Widget controlUnitBuilder(
  ControllerStateNotifier controllerState,
  ControlUnit unit,
  BoxConstraints constraint,
) {
  final bool isGroup =
      (unit is ButtonGroupControlUnit || unit is DpadControlUnit);

  final double rawSize =
      math.min(constraint.maxHeight, constraint.maxWidth) * unit.dimension;
  final double size = clampDouble(
    rawSize,
    _minControlSize * (isGroup ? 1.5 : 1),
    _maxControlSize * (isGroup ? 1.5 : 1),
  );

  return Align(
    alignment: AlignmentGeometry.xy(unit.xAnchor.factor, unit.yAnchor.factor),
    child: Transform.translate(
      offset: Offset(
        unit.xOffset * (constraint.maxWidth / 3),
        unit.yOffset * (constraint.maxHeight / 3),
      ),
      child: switch (unit) {
        AnalogControlUnit() => ThumbstickControl(
          size: size,
          onStickUpdate: (x, y) => controllerState.applyContinuousPair(
            xTarget: unit.xTarget,
            x: x,
            yTarget: unit.yTarget,
            y: y,
          ),
        ),
        DpadControlUnit() => DpadControl(
          size: size,
          onContinuousUpdate: (unit.target is GenericDpadTarget)
              ? (value) => controllerState.setGenericDpad(value)
              : (_) {},
          onSeparatedUpdate: (unit.target is XInputDpadTarget)
              ? (up, right, down, left) =>
                    controllerState.setXInputDpad(up, right, down, left)
              : (_, _, _, _) {},
        ),
        ButtonControlUnit() => ButtonControl(
          shape: unit.shape,
          dimension: size,
          onStateChanged: (state) =>
              _applyPressTarget(controllerState, unit.targetButton, state),
          child: (unit.iconChild != null)
              ? Icon(unit.iconChild!.data)
              : BodyText(unit.textChild ?? "Btn", textAlign: .center),
        ),
        ButtonGroupControlUnit() => ButtonGroupControl(
          size: size,
          buttons: [
            for (final button in unit.buttons)
              ButtonGroupControlButton(
                shape: unit.shape == .bean ? .circle : unit.shape,
                child: (button.iconChild != null)
                    ? Icon(button.iconChild!.data)
                    : button.textChild != null
                    ? BodyText(button.textChild!)
                    : null,
              ),
          ],
          onButtonStateChanged: (index, state) => _applyPressTarget(
            controllerState,
            unit.buttons[index].targetButton,
            state,
          ),
        ),
        SteerControlUnit() => SteerControl(
          size: size,
          maxRotationDegrees: unit.maxRotationDegree,
          returnToCenter: unit.returnToCenter,
          centerSpeedDegreesPerSecond: unit.centerDegreePerSecond,
          onChanged: (value) =>
              controllerState.applyContinuousTarget(unit.axisTarget, value),
        ),
        _ => SizedBox.shrink(),
      },
    ),
  );
}

/// Applies a press/release [target] to [controllerState].
void _applyPressTarget(
  ControllerStateNotifier controllerState,
  PressTarget target,
  bool state,
) {
  switch (target) {
    case XInputButtonTarget(button: var button):
      controllerState.setXInputButton(button.mask, state);
    case GenericButtonTarget(index: var index):
      controllerState.setGenericButton(index, state);
    case ContinuousTarget continuousTarget:
      // Axes and triggers are continuous: a pressed button is full
      // deflection, released returns to rest (inversion still applies).
      controllerState.applyContinuousTarget(
        continuousTarget,
        state ? 1.0 : 0.0,
      );
  }
}
