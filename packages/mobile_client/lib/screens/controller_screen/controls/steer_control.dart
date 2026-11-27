import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// A draggable steering wheel.
///
/// The wheel is rotated by dragging around its centre, like grabbing the rim
/// of a real wheel. [onChanged] reports the current rotation as a normalized
/// value in `-1..1`, where `-1` is full counter-clockwise (left), `0` is
/// centred and `1` is full clockwise (right).
///
/// Multiply the reported value by [maxRotationDegrees] to get the rotation in
/// degrees.
class SteerControl extends StatefulWidget {
  const new({
    super.key,
    this.size = 240.0,
    this.maxRotationDegrees = 135.0,
    this.returnToCenter = true,
    this.centerSpeedDegreesPerSecond = 270.0,
    this.onChanged,
  }) : assert(size > 0),
       assert(maxRotationDegrees > 0),
       assert(centerSpeedDegreesPerSecond > 0);

  /// Width and height of the wheel.
  final double size;

  /// Maximum rotation from the centre in either direction.
  ///
  /// The wheel can turn `-maxRotationDegrees` (left) to
  /// `maxRotationDegrees` (right).
  final double maxRotationDegrees;

  /// Whether the wheel returns to the centre after the pointer is released.
  ///
  /// The return is driven by a frame ticker at a constant
  /// [centerSpeedDegreesPerSecond], so a larger rotation simply takes longer
  /// instead of snapping back.
  final bool returnToCenter;

  /// Constant speed of the return-to-centre movement in degrees per second.
  final double centerSpeedDegreesPerSecond;

  /// Called with the current normalized value whenever it changes.
  ///
  /// This includes the moment the wheel is grabbed, every movement, the
  /// moment of release, and every step while it returns to the centre.
  final ValueChanged<double>? onChanged;

  @override
  State<SteerControl> createState() => _SteerControlState();
}

class _SteerControlState extends State<SteerControl>
    with SingleTickerProviderStateMixin {
  /// Angle changes within this radius around the centre are ignored.
  ///
  /// Near the centre a tiny finger movement covers a huge angle, which would
  /// otherwise make the wheel jitter or snap around unpredictably.
  static const double _deadZoneFactor = 0.08;
  static const double _minDeadZoneRadius = 12.0;

  /// Upper bound for the angle change of a single pointer event.
  ///
  /// This filters out the artificial jump that happens when the pointer
  /// crosses the dead zone or a stray pointer takes over. A real flick is far
  /// below this limit.
  static const double _maxAngleDeltaPerEvent = math.pi / 3;

  late final Ticker _centerTicker;

  /// Elapsed time of the previous centering tick, used to make the return
  /// speed independent of the frame rate.
  Duration _lastCenterTick = Duration.zero;

  /// Current rotation in radians. Positive values rotate clockwise.
  double _rotation = 0;

  /// The pointer that currently owns the wheel.
  int? _activePointer;

  /// Previous pointer angle in radians, or `null` while inside the dead zone.
  double? _lastPointerAngle;

  double get _maxRotationRadians => widget.maxRotationDegrees * math.pi / 180.0;

  double get _normalized => (_rotation / _maxRotationRadians).clamp(-1.0, 1.0);

  Offset get _center {
    final size = context.size;
    if (size == null) {
      return Offset(widget.size / 2, widget.size / 2);
    }
    return size.center(Offset.zero);
  }

  double get _deadZoneRadius =>
      math.max(_minDeadZoneRadius, widget.size * _deadZoneFactor);

  @override
  void initState() {
    super.initState();
    _centerTicker = createTicker(_onCenterTick);
  }

  @override
  void didUpdateWidget(SteerControl oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.maxRotationDegrees == widget.maxRotationDegrees) return;

    final clamped = _rotation.clamp(-_maxRotationRadians, _maxRotationRadians);
    if (clamped == _rotation) return;

    _rotation = clamped;
    _emit();
  }

  @override
  void dispose() {
    _centerTicker.dispose();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_activePointer != null) return;

    // The Listener is square but the wheel is round: ignore the transparent
    // corners so a resting palm does not grab the wheel.
    if (!_isInsideWheel(event.localPosition)) return;

    // A new grab cancels an ongoing return to the centre.
    _stopReturnToCenter();

    _activePointer = event.pointer;
    _lastPointerAngle = _angleIfOutsideDeadZone(event.localPosition);

    _emit();
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;

    final relativePosition = event.localPosition - _center;
    if (relativePosition.distance < _deadZoneRadius) {
      // Pause tracking so leaving the dead zone cannot cause a jump.
      _lastPointerAngle = null;
      return;
    }

    final angle = math.atan2(relativePosition.dy, relativePosition.dx);
    final lastAngle = _lastPointerAngle;
    _lastPointerAngle = angle;

    // First valid sample only establishes the reference angle.
    if (lastAngle == null) return;

    // Shortest signed difference, so crossing the -pi/pi seam is smooth.
    var delta = math.atan2(
      math.sin(angle - lastAngle),
      math.cos(angle - lastAngle),
    );
    delta = delta.clamp(-_maxAngleDeltaPerEvent, _maxAngleDeltaPerEvent);

    _setRotation(_rotation + delta);
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    _releaseWheel();
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _releaseWheel();
  }

  void _releaseWheel() {
    _activePointer = null;
    _lastPointerAngle = null;

    _emit();

    if (widget.returnToCenter && _rotation != 0) {
      _startReturnToCenter();
    }
  }

  void _startReturnToCenter() {
    _lastCenterTick = Duration.zero;
    _centerTicker.start();
  }

  void _stopReturnToCenter() {
    _centerTicker.stop();
    _lastCenterTick = Duration.zero;
  }

  void _onCenterTick(Duration elapsed) {
    final delta = elapsed - _lastCenterTick;
    _lastCenterTick = elapsed;

    final radiansPerSecond =
        widget.centerSpeedDegreesPerSecond * math.pi / 180.0;
    final step =
        radiansPerSecond *
        (delta.inMicroseconds / Duration.microsecondsPerSecond);

    // Move towards zero at a constant speed, without overshooting it.
    final next = _rotation > 0
        ? math.max(0.0, _rotation - step)
        : math.min(0.0, _rotation + step);

    _setRotation(next);

    if (next == 0) {
      _stopReturnToCenter();
    }
  }

  void _setRotation(double radians) {
    final clamped = radians.clamp(-_maxRotationRadians, _maxRotationRadians);
    if (clamped == _rotation) return;

    setState(() => _rotation = clamped);
    _emit();
  }

  void _emit() {
    widget.onChanged?.call(_normalized);
  }

  bool _isInsideWheel(Offset localPosition) {
    final size = context.size;
    final radius = size == null ? widget.size / 2 : size.shortestSide / 2;
    return (localPosition - _center).distance <= radius;
  }

  /// Angle of [localPosition] around the wheel centre, or `null` if it is
  /// inside the dead zone.
  double? _angleIfOutsideDeadZone(Offset localPosition) {
    final relativePosition = localPosition - _center;
    if (relativePosition.distance < _deadZoneRadius) return null;
    return math.atan2(relativePosition.dy, relativePosition.dx);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerCancel,
        child: Transform.rotate(
          angle: _rotation,
          child: Image.asset(
            "assets/controls/steering_wheel_a.png",
            width: widget.size,
            height: widget.size,
            fit: .contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}
