import 'package:flutter/material.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:mobile_client/domain/layouts/entities/control_button_shape.dart';
import 'package:ui/ui.dart';

class ButtonControl extends StatefulWidget {
  const new({
    super.key,
    this.shape = .circle,
    this.dimension = 80.0,
    this.onStateChanged,
    this.child,
    this.pressed,
  });

  /// Shape of the button.
  final ControlButtonShape shape;

  /// Width and height of the button.
  ///
  /// If [shape] is set to `ButtonShape.bean`,
  /// the width would be 1.5x the height
  final double dimension;

  /// State of this button has changed.
  final void Function(bool state)? onStateChanged;

  /// Widget to show on top of the button.
  final Widget? child;

  /// When non-null, the button is controlled by its parent.
  ///
  /// The parent owns the pressed state and pointer handling; the button only
  /// renders [pressed]. When null, the button toggles itself on touch.
  final bool? pressed;

  @override
  State<ButtonControl> createState() => _ButtonControlState();
}

class _ButtonControlState extends State<ButtonControl> {
  AudioSource? pressSound;
  AudioSource? releaseSound;

  bool state = false;

  bool get _isPressed => widget.pressed ?? state;

  void toggleState() {
    if (widget.pressed != null) return;

    setState(() {
      state = !state;
    });

    if (pressSound != null && releaseSound != null) {
      SoLoud.instance.play(state ? pressSound! : releaseSound!, volume: 0.8);
    }

    widget.onStateChanged?.call(state);
  }

  void _loadSounds() async {
    pressSound = await SoLoud.instance.loadAsset("assets/sfx/button_press.wav");
    releaseSound = await SoLoud.instance.loadAsset(
      "assets/sfx/button_release.wav",
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.pressed == null) _loadSounds();
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.dimension * (widget.shape == .bean ? 1.5 : 1.0);
    final isControlled = widget.pressed != null;

    return Listener(
      onPointerDown: isControlled ? null : (_) => toggleState(),
      onPointerCancel: isControlled ? null : (_) => toggleState(),
      onPointerUp: isControlled ? null : (_) => toggleState(),
      child: SizedBox(
        width: width,
        height: widget.dimension,
        child: Transform.scale(
          scale: _isPressed ? 0.9 : 1.0,
          child: Stack(
            alignment: .center,
            children: [
              Image.asset(
                widget.shape.assetPath,
                width: width,
                height: widget.dimension,
                fit: .contain,
              ),
              Center(child: widget.child),
              Opacity(
                opacity: _isPressed ? 0.2 : 0.0,
                child: Image.asset(
                  widget.shape.assetPath,
                  width: width,
                  height: widget.dimension,
                  fit: .contain,
                  color: AppColors.surfaceDarker,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
