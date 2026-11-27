import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mobile_client/domain/layouts/entities/control_button_shape.dart';
import 'package:mobile_client/screens/controller_screen/controls/button_control.dart';

/// Visual configuration for one button in a [ButtonGroupControl].
class ButtonGroupControlButton {
  const ButtonGroupControlButton({
    this.shape = ControlButtonShape.circle,
    this.child,
  });

  /// Shape of the button face.
  final ControlButtonShape shape;

  /// Widget to show on top of the button.
  final Widget? child;
}

/// A group of up to 4 buttons arranged by count.
///
/// The group owns the pointer, so sliding across it releases the previous
/// button and presses the one under the pointer, like a dpad.
///
/// - 1 button: centered, like a standard button.
/// - 2 buttons: horizontal.
/// - 3 buttons: the third on top, the first two on the bottom.
/// - 4 buttons: diamond layout (top, right, bottom, left).
class ButtonGroupControl extends StatefulWidget {
  const ButtonGroupControl({
    super.key,
    required this.size,
    required this.buttons,
    this.onButtonStateChanged,
  }) : assert(buttons.length >= 1 && buttons.length <= 4);

  /// Total width and height of the group.
  final double size;

  /// Buttons to display, in order.
  final List<ButtonGroupControlButton> buttons;

  /// Called when the pressed button changes.
  final void Function(int index, bool state)? onButtonStateChanged;

  /// Size of one button when [count] buttons share a group of [size].
  ///
  /// A single button fills the whole group, so it behaves like a standalone
  /// button of the same dimension. Multiple buttons are smaller so they fit
  /// inside the group without overlapping.
  static double buttonDimension(double size, int count) {
    if (count == 1) return size;
    return size * 0.4;
  }

  @override
  State<ButtonGroupControl> createState() => _ButtonGroupControlState();
}

class _ButtonGroupControlState extends State<ButtonGroupControl> {
  int? _pressedIndex;
  int? _activePointer;

  @override
  Widget build(BuildContext context) {
    final elementSpacedSize = widget.size / 2;
    final elementSpacing = elementSpacedSize / 10;
    final elementOffset = elementSpacedSize / 2;

    final offsets = _offsetsForCount(
      widget.buttons.length,
      elementOffset: elementOffset,
      elementSpacing: elementSpacing,
    );

    final buttonSize = ButtonGroupControl.buttonDimension(
      widget.size,
      widget.buttons.length,
    );

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (_activePointer != null) return;
        _activePointer = event.pointer;
        _updatePressed(event.localPosition);
      },
      onPointerMove: (event) {
        if (event.pointer != _activePointer) return;
        _updatePressed(event.localPosition);
      },
      onPointerUp: (event) {
        if (event.pointer != _activePointer) return;
        _activePointer = null;
        _releaseAll();
      },
      onPointerCancel: (event) {
        if (event.pointer != _activePointer) return;
        _activePointer = null;
        _releaseAll();
      },
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (var i = 0; i < widget.buttons.length; i++)
              Transform.translate(
                offset: offsets[i],
                child: ButtonControl(
                  shape: widget.buttons[i].shape,
                  dimension: buttonSize,
                  pressed: _pressedIndex == i,
                  child: widget.buttons[i].child,
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _updatePressed(Offset position) {
    final index = _buttonIndexAt(position);
    if (index == _pressedIndex) return;

    final previous = _pressedIndex;
    setState(() => _pressedIndex = index);

    if (previous != null) {
      widget.onButtonStateChanged?.call(previous, false);
    }
    if (index != null) {
      widget.onButtonStateChanged?.call(index, true);
    }
  }

  void _releaseAll() {
    final previous = _pressedIndex;
    if (previous == null) return;

    setState(() => _pressedIndex = null);
    widget.onButtonStateChanged?.call(previous, false);
  }

  /// Which button is under [position], or null when outside the group.
  ///
  /// The regions do not overlap: 2 buttons split on x, 3 split on y then x,
  /// and 4 split by angle around the center.
  int? _buttonIndexAt(Offset position) {
    final half = widget.size / 2;
    final relative = Offset(position.dx - half, position.dy - half);
    final elementSpacing = half / 10;
    final margin = elementSpacing;

    if (relative.dx.abs() > half + margin ||
        relative.dy.abs() > half + margin) {
      return null;
    }

    switch (widget.buttons.length) {
      case 1:
        return 0;
      case 2:
        return relative.dx < 0 ? 0 : 1;
      case 3:
        if (relative.dy < 0) return 2;
        return relative.dx < 0 ? 0 : 1;
      case 4:
        // Leave the center free so a tap in the middle does not pick a
        // random diagonal.
        if (relative.distance < elementSpacing) return null;

        final degrees =
            (math.atan2(relative.dy, relative.dx) * 180 / math.pi + 360) % 360;
        if (degrees >= 315 || degrees < 45) return 1; // right
        if (degrees < 135) return 2; // bottom
        if (degrees < 225) return 3; // left
        return 0; // top
      default:
        return null;
    }
  }

  static List<Offset> _offsetsForCount(
    int count, {
    required double elementOffset,
    required double elementSpacing,
  }) {
    final o = elementOffset + elementSpacing;
    return switch (count) {
      1 => const [Offset.zero],
      2 => [Offset(-o, 0), Offset(o, 0)],
      3 => [Offset(-o, o * 0.6), Offset(o, o * 0.6), Offset(0, -o)],
      4 => [Offset(0, -o), Offset(o, 0), Offset(0, o), Offset(-o, 0)],
      _ => const [Offset.zero],
    };
  }
}
