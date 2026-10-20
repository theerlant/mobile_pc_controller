import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class LoadingPainter extends CustomPainter {
  const new(this.progress, {this.radius = 0.6, this.circularness = 0.5});

  final double progress;
  final double radius;

  /// Sweeping gradient angles. `1` means the sweep covers the entire circle.
  final double circularness;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;

    final sweepGrad = SweepGradient(
      colors: const [
        Colors.transparent,
        AppColors.primary,
        AppColors.primary,
        Colors.transparent,
      ],
      stops: const [0.0, 0.4, 0.6, 1],
      startAngle: 0.0,
      endAngle: math.pi * 2 * circularness,
    );

    final radialGrad = RadialGradient(
      colors: [Colors.transparent, Colors.black87],
      radius: radius,
      stops: [0.3, 1.0],
    );

    canvas.saveLayer(rect, Paint());
    // Draw color gradient first
    canvas.drawRect(rect, Paint()..shader = sweepGrad.createShader(rect));
    canvas.drawRect(
      rect,
      Paint()
        ..shader = radialGrad.createShader(rect)
        ..blendMode = .dstIn,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(LoadingPainter old) => old.progress != progress;
}
