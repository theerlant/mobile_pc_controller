import 'package:flutter/material.dart';

import '../theme/app_borders.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Slow indeterminate linear loading bar.
///
/// A lightweight replacement for [LinearProgressIndicator] with a calmer,
/// slower sweep. The stock indicator cycles in ~1.5s; this one defaults to
/// [duration] of 2.8s so waiting/connecting states feel less frantic.
///
/// The bar sweeps left-to-right across the full width, using
/// [AppColors.primary] on a transparent track to match [AppTheme].
class SlowLoadingBar extends StatefulWidget {
  final double height;

  /// One full sweep across the track. Increase for an even calmer feel.
  final Duration duration;

  /// Fraction of the track width taken by the moving bar (0 < x < 1).
  final double barFraction;

  final Color color;
  final Color backgroundColor;
  final BorderRadius borderRadius;

  const SlowLoadingBar({
    super.key,
    this.height = 6.0,
    this.duration = const Duration(milliseconds: 2000),
    this.barFraction = 0.35,
    this.color = AppColors.primary,
    this.backgroundColor = Colors.transparent,
    this.borderRadius = AppBorders.fieldRadius,
  }) : assert(barFraction > 0 && barFraction < 1);

  @override
  State<SlowLoadingBar> createState() => _SlowLoadingBarState();
}

class _SlowLoadingBarState extends State<SlowLoadingBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void didUpdateWidget(SlowLoadingBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
      _controller
        ..reset()
        ..repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        borderRadius: widget.borderRadius,
      ),
      clipBehavior: Clip.hardEdge,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final trackWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          final barWidth = trackWidth * widget.barFraction;
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              // Sweep from fully off-screen left to fully off-screen right.
              final left =
                  _controller.value * (trackWidth + barWidth) - barWidth;
              return Stack(
                children: [
                  Positioned(
                    left: left,
                    top: 0,
                    bottom: 0,
                    width: barWidth,
                    child: child!,
                  ),
                ],
              );
            },
            child: Container(
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: widget.borderRadius,
              ),
            ),
          );
        },
      ),
    );
  }
}
