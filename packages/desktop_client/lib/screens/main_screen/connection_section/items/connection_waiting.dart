import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

class ConnectionWaiting extends StatefulWidget {
  const new({super.key});

  @override
  State<ConnectionWaiting> createState() => _ConnectionWaitingState();
}

class _ConnectionWaitingState extends State<ConnectionWaiting> {
  Size _boxSize = Size.zero;

  @override
  Widget build(BuildContext context) {
    return MeasuredSize(
      onSize: (size) => setState(() => _boxSize = size),
      child: SizedBox(
        width: double.infinity,
        child: Stack(
          children: [
            /// Custom loading background painter
            Center(
              child: Transform.scale(
                scaleX: (_boxSize.width / 200) * 1.8,
                scaleY: _boxSize.height / 200 + 1.1,
                child: RepeatingAnimationBuilder<double>(
                  animatable: Tween(begin: 0, end: 1),
                  duration: const Duration(seconds: 6),
                  repeatMode: .restart,
                  builder: (context, progress, child) {
                    return Transform.rotate(
                      angle: progress * (math.pi * 2),
                      child: CustomPaint(
                        painter: LoadingPainter(progress),
                        size: Size.square(200),
                      ),
                    );
                  },
                ),
              ),
            ),

            /// Content
            SizedBox(
              width: double.infinity,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: AppSpacings.paddingSmall,
                children: [
                  const BodyText.large(
                    "Waiting for connection",
                    textAlign: TextAlign.center,
                  ),
                  const LabelText.section(
                    "find this device on the mobile app",
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
