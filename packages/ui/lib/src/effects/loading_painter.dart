import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class LoadingPainter extends CustomPainter {
  const new(this.progress, {this.radius = 0.6, this.circularness = 0.5});

  /// Animation progress in `[0, 1]`. One full turn per unit.
  final double progress;

  final double radius;

  /// Sweeping gradient angles. `1` means the sweep covers the entire circle.
  final double circularness;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final Rect rect = Offset.zero & size;
    final double side = size.longestSide;

    // Paint the effect in a square, then stretch it over the whole canvas so
    // the glow follows the card's aspect ratio. Only the gradient rotates,
    // never the square itself, so no square edge can cut through the effect.
    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.scale(size.width / side, size.height / side);
    canvas.translate(-side / 2, -side / 2);

    final Rect square = Rect.fromLTWH(0, 0, side, side);

    final SweepGradient sweepGrad = SweepGradient(
      colors: const [
        Colors.transparent,
        AppColors.primary,
        AppColors.primary,
        Colors.transparent,
      ],
      stops: const [0.0, 0.4, 0.6, 1.0],
      endAngle: math.pi * 2 * circularness,
      transform: GradientRotation(progress * math.pi * 2),
    );

    final RadialGradient radialGrad = RadialGradient(
      colors: const [Colors.transparent, Colors.black45],
      radius: radius,
      stops: const [0.3, 1.0],
    );

    canvas.saveLayer(square, Paint());
    // Draw the colored sweep first, then keep only the part inside the
    // radial falloff (`dstIn` uses the source alpha as a mask).
    canvas.drawRect(square, Paint()..shader = sweepGrad.createShader(square));
    canvas.drawRect(
      square,
      Paint()
        ..shader = radialGrad.createShader(square)
        ..blendMode = .dstIn,
    );
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(LoadingPainter old) =>
      old.progress != progress ||
      old.radius != radius ||
      old.circularness != circularness;
}
