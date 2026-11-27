import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

enum DpadDirection {
  up,
  upRight,
  right,
  downRight,
  down,
  downLeft,
  left,
  upLeft;

  /// Get [DpadDirection] from angle in degree `0 - 360`
  static DpadDirection fromAngle(double angle) {
    // Assuming angleDegNorm is already normalized between 0 and 360
    if (angle <= 30 || angle > 330) return DpadDirection.up;
    if (angle <= 60) return DpadDirection.upRight;
    if (angle <= 120) return DpadDirection.right;
    if (angle <= 150) return DpadDirection.downRight;
    if (angle <= 210) return DpadDirection.down;
    if (angle <= 240) return DpadDirection.downLeft;
    if (angle <= 300) return DpadDirection.left;

    return DpadDirection.upLeft; // Covers 300 to 330
  }
}

class DpadControl extends StatefulWidget {
  const new({
    super.key,
    this.onContinuousUpdate,
    this.onSeparatedUpdate,
    this.size = 180.0,
  });

  /// D-Pad value updates in continuous value.
  /// [value] can be `0 to 36000` starting from north clockwise,
  /// or `-1` when released.
  final void Function(int value)? onContinuousUpdate;

  /// D-Pad value updates in separated boolean for each directions.
  final void Function(bool up, bool right, bool down, bool left)?
  onSeparatedUpdate;

  /// Total width and height of the DPAD
  final double size;

  @override
  State<DpadControl> createState() => _DpadControlState();
}

class _DpadControlState extends State<DpadControl> with WidgetsBindingObserver {
  late double elementSpacedSize;
  late double elementSpacing;
  late double elementSize;
  late double elementOffset;
  late double gestureOverhead;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    _updateSizes();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    setState(() {
      _updateSizes();
    });
  }

  void _updateSizes() {
    elementSpacedSize = (widget.size / 2);
    elementSpacing = elementSpacedSize / 10;
    elementSize = elementSpacedSize - elementSpacing;
    elementOffset = elementSpacedSize / 2;
    gestureOverhead = elementSpacing / 12;
  }

  bool up = false;
  bool down = false;
  bool left = false;
  bool right = false;

  int continuous = -1;
  DpadDirection? currentDirection;

  void onPanEnd() {
    setState(() {
      left = right = up = down = false;
      currentDirection = null;
      continuous = -1;
    });

    widget.onContinuousUpdate?.call(continuous);
    widget.onSeparatedUpdate?.call(false, false, false, false);
  }

  void onPanUpdate(Offset pos) {
    // Pos relative from center
    final relativePos = Offset(
      pos.dx - elementSpacedSize,
      pos.dy - elementSpacedSize,
    );

    // Out of bound detection
    if (relativePos.distance > elementSpacedSize + gestureOverhead) {
      onPanEnd();
      return;
    }

    // Calculate angle
    final angle = math.atan2(relativePos.dy, relativePos.dx) + (math.pi / 2);
    final angleDeg = angle * (180 / math.pi);
    final angleDegNorm = (angleDeg + 360.0) % 360.0;

    // Determine region
    final dir = DpadDirection.fromAngle(angleDegNorm);

    // Report the continuous angle only when it actually changed.
    final nextContinuous = (angleDegNorm * 100).floor();
    if (nextContinuous != continuous) {
      continuous = nextContinuous;
      widget.onContinuousUpdate?.call(nextContinuous);
    }

    // Skip if direction doesn't change
    if (dir == currentDirection) {
      return;
    }

    setState(() {
      currentDirection = dir;
      left = right = up = down = false;
      switch (dir) {
        case .up:
          up = true;
        case .upRight:
          up = right = true;
        case .right:
          right = true;
        case .downRight:
          down = right = true;
        case .down:
          down = true;
        case .downLeft:
          down = left = true;
        case .left:
          left = true;
        case .upLeft:
          up = left = true;
      }
    });
    widget.onSeparatedUpdate?.call(up, right, down, left);
  }

  Widget dpadElement(
    String asset, {
    required bool state,
    Offset offset = .zero,
  }) => SizedBox.square(
    dimension: elementSize,
    child: Transform.scale(
      scale: state ? 0.96 : 1.0,
      child: Transform.translate(
        offset: offset,
        child: Stack(
          children: [
            Image.asset(
              asset,
              width: elementSize,
              height: elementSize,
              fit: .cover,
            ),
            Opacity(
              opacity: state ? 0.2 : 0.0,
              child: Image.asset(
                asset,
                width: elementSize,
                height: elementSize,
                fit: .cover,
                color: AppColors.surfaceDarker,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: .center,
      children: [
        /** Dpad controls from north clockwise */
        dpadElement(
          "assets/controls/dpad_element_north.png",
          state: up,
          offset: Offset(0, -elementOffset - elementSpacing),
        ),
        dpadElement(
          "assets/controls/dpad_element_east.png",
          state: right,
          offset: Offset(elementOffset + elementSpacing, 0),
        ),
        dpadElement(
          "assets/controls/dpad_element_south.png",
          state: down,
          offset: Offset(0, elementOffset + elementSpacing),
        ),
        dpadElement(
          "assets/controls/dpad_element_west.png",
          state: left,
          offset: Offset(-elementOffset - elementSpacing, 0),
        ),

        /// Central detector
        Listener(
          onPointerDown: (event) => onPanUpdate(event.localPosition),
          onPointerMove: (event) => onPanUpdate(event.localPosition),
          onPointerCancel: (_) => onPanEnd(),
          onPointerUp: (_) => onPanEnd(),
          child: Container(
            width: elementSpacedSize * 2,
            height: elementSpacedSize * 2,
            color: Colors.transparent,
          ),
        ),
      ],
    );
  }
}
