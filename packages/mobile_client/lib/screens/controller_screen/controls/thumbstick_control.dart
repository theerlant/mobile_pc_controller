import 'package:flutter/material.dart';

class ThumbstickControl extends StatefulWidget {
  const new({super.key, this.onStickUpdate, this.size = 100})
    : thumbSize = size * sizeToThumbRatio,
      padRadius = size / 2,
      travelRadius = (size - (size * sizeToThumbRatio) + 20.0) / 2;

  static const sizeToThumbRatio = 0.8;

  final double size;
  final double thumbSize;
  final double padRadius;
  final double travelRadius;

  final void Function(double normX, double normY)? onStickUpdate;

  @override
  State<ThumbstickControl> createState() => _ThumbstickControlState();
}

class _ThumbstickControlState extends State<ThumbstickControl> {
  /// Normalized deflection inside the unit circle.
  ///
  /// The length is `0..1` and the angle matches the drag, so diagonal input
  /// is limited to the same magnitude as cardinal input.
  Offset currentPosition = Offset.zero;

  void onPadUpdate(Offset pos) {
    // Drag vector relative to the pad's centre.
    final relativePos = pos - Offset(widget.padRadius, widget.padRadius);

    // Map the pad radius to `0..1`, then project onto the unit circle.
    // Clamping each axis separately would turn the gate into a square and
    // let a 45 degree drag reach `(1, 1)` instead of staying on the circle.
    final normalizedPos = _clampToUnitCircle(relativePos / widget.padRadius);

    setState(() => currentPosition = normalizedPos);

    // We ALWAYS invert the Y Position
    widget.onStickUpdate?.call(normalizedPos.dx, normalizedPos.dy * -1);
  }

  /// Project [value] onto the unit circle, preserving its direction.
  static Offset _clampToUnitCircle(Offset value) {
    final distance = value.distance;
    if (distance <= 1.0) return value;
    return value / distance;
  }

  void onPanEnd() {
    if (currentPosition == Offset.zero) return;
    setState(() => currentPosition = Offset.zero);

    widget.onStickUpdate?.call(0, 0);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: Listener(
        onPointerDown: (event) => onPadUpdate(event.localPosition),
        onPointerMove: (event) => onPadUpdate(event.localPosition),
        onPointerUp: (_) => onPanEnd(),
        onPointerCancel: (_) => onPanEnd(),
        child: Stack(
          alignment: .center,
          children: [
            Image.asset(
              "assets/controls/joystick_circle_pad_d.png",
              width: widget.size,
              height: widget.size,
              fit: .contain,
            ),
            Transform.translate(
              // Travel, not the pad radius: the thumb is 100px wide inside a
              // 140px pad, so its centre may only move 20px before it clips.
              offset: currentPosition * widget.travelRadius,
              child: Image.asset(
                "assets/controls/joystick_circle_nub_a.png",
                width: widget.thumbSize,
                height: widget.thumbSize,
                fit: .contain,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
