import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class LoadingPainter extends CustomPainter {
  const new(this.progress);

  final double progress;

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
      endAngle: math.pi,
    );

    const radialGrad = RadialGradient(
      colors: [Colors.transparent, Colors.black87],
      radius: 0.6,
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
