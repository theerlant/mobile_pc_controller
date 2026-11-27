import 'package:core/controller_state/control_target.dart';
import 'package:core/controller_state/controller_state_notifier.dart';

/// Applies typed [ControlTarget]s to a [ControllerStateNotifier].
///
/// Layout JSON parses a control's target once; these helpers are the single
/// place where a target turns into a notifier call. Control widgets should go
/// through them instead of hard-coding a setter per control.
extension ControlTargetBinding on ControllerStateNotifier {
  /// Writes one continuous [value] to [target].
  ///
  /// The value is inverted and clamped according to the target's
  /// [ContinuousTarget.inverted] flag and [ContinuousTarget.range].
  void applyContinuousTarget(ContinuousTarget target, double value) {
    _writeTarget(target, _resolveTargetValue(target, value));
  }

  /// Writes both axes of a two-axis control to [xTarget] and [yTarget].
  ///
  /// A two-axis control is a single physical input, so the axes are applied
  /// together whenever they drive the same device. Writing them one at a time
  /// would stream an intermediate frame of pure x/y movement before the
  /// diagonal settles.
  void applyContinuousPair({
    required ContinuousTarget xTarget,
    required double x,
    required ContinuousTarget yTarget,
    required double y,
  }) {
    final xValue = _resolveTargetValue(xTarget, x);
    final yValue = _resolveTargetValue(yTarget, y);

    // Both axes of one XInput thumb: the notifier accepts them as a pair.
    if (xTarget is XInputThumbTarget &&
        yTarget is XInputThumbTarget &&
        xTarget.stick == yTarget.stick &&
        xTarget.axis == ThumbstickAxis.x &&
        yTarget.axis == ThumbstickAxis.y) {
      switch (xTarget.stick) {
        case XInputThumbstick.left:
          setXInputLeftThumb(xValue, yValue);
          return;
        case XInputThumbstick.right:
          setXInputRightThumb(xValue, yValue);
          return;
      }
    }

    // Two generic axes: one update covers both.
    if (xTarget is GenericAxisTarget && yTarget is GenericAxisTarget) {
      final values = {xTarget.axis: xValue, yTarget.axis: yValue};

      setGenericAxisNormalized(
        x: values[GenericAxis.x],
        y: values[GenericAxis.y],
        z: values[GenericAxis.z],
        rx: values[GenericAxis.rx],
        ry: values[GenericAxis.ry],
        rz: values[GenericAxis.rz],
      );
      return;
    }

    _writeTarget(xTarget, xValue);
    _writeTarget(yTarget, yValue);
  }

  /// Writes one already-resolved [value] to the device [target] points at.
  void _writeTarget(ContinuousTarget target, double value) {
    switch (target) {
      case GenericAxisTarget(:final axis):
        switch (axis) {
          case GenericAxis.x:
            setGenericAxisNormalized(x: value);
          case GenericAxis.y:
            setGenericAxisNormalized(y: value);
          case GenericAxis.z:
            setGenericAxisNormalized(z: value);
          case GenericAxis.rx:
            setGenericAxisNormalized(rx: value);
          case GenericAxis.ry:
            setGenericAxisNormalized(ry: value);
          case GenericAxis.rz:
            setGenericAxisNormalized(rz: value);
        }

      case XInputThumbTarget(:final stick, :final axis):
        final xinput = state.xinputState;
        final isLeft = stick == XInputThumbstick.left;

        // A thumb needs both axes: keep the one this target does not drive.
        final nextX = axis == ThumbstickAxis.x
            ? value
            : (isLeft ? xinput.leftThumbX : xinput.rightThumbX);
        final nextY = axis == ThumbstickAxis.y
            ? value
            : (isLeft ? xinput.leftThumbY : xinput.rightThumbY);

        if (isLeft) {
          setXInputLeftThumb(nextX, nextY);
        } else {
          setXInputRightThumb(nextX, nextY);
        }

      case XInputTriggerTarget(:final trigger):
        if (trigger == XInputTrigger.left) {
          setXInputLeftTrigger(value);
        } else {
          setXInputRightTrigger(value);
        }
    }
  }
}

/// Applies [target]'s inversion, then clamps [value] to its range.
double _resolveTargetValue(ContinuousTarget target, double value) {
  final isUnipolar = target.range == TargetRange.unipolar;

  // Inversion flips the direction of travel. On a bipolar axis that is a
  // negation; on a unipolar axis (trigger) the mirror is `1 - value`, since
  // negating `0..1` would just clamp back to `0`.
  final oriented = target.inverted
      ? (isUnipolar ? 1.0 - value : -value)
      : value;

  return isUnipolar
      ? oriented.clamp(0.0, 1.0).toDouble()
      : oriented.clamp(-1.0, 1.0).toDouble();
}
