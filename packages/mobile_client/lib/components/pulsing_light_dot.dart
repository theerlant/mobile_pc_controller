import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

class PulsingLightDot extends StatefulWidget {
  const new({
    super.key,
    this.dotSizeFraction = 0.2,
    this.pulseScale = 2.5,
    this.duration = const Duration(seconds: 3),
  });

  /// Starting fraction size of the dot
  final double dotSizeFraction;

  /// Pulse size scaled from [dotSizeFraction]
  final double pulseScale;

  /// Durations of each pulses
  final Duration duration;

  @override
  State<PulsingLightDot> createState() => _PulsingLightDotState();
}

class _PulsingLightDotState extends State<PulsingLightDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  late final List<Animation<double>> _pulses;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(vsync: this, value: 0.0);

    _pulses = [
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.4)),
      CurvedAnimation(parent: _controller, curve: const Interval(0.3, 0.7)),
      CurvedAnimation(parent: _controller, curve: const Interval(0.6, 1.0)),
    ];

    _controller.repeat(min: 0, max: 1, period: widget.duration);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, child) => Stack(
          alignment: .center,
          children: <Widget>[
            // Base non-pulse
            FractionallySizedBox(
              widthFactor: widget.dotSizeFraction,
              heightFactor: widget.dotSizeFraction,
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.primaryBrighter,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            ..._pulses.map(
              (animation) => Transform.scale(
                scale: 1 + (animation.value * widget.pulseScale),
                child: Opacity(
                  opacity: Curves.easeOut.transform(1 - (animation.value)),
                  child: FractionallySizedBox(
                    widthFactor: widget.dotSizeFraction,
                    heightFactor: widget.dotSizeFraction,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ].reversed.toList(),
        ),
      ),
    );
  }
}
