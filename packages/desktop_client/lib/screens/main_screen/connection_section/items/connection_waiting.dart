import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

class ConnectionWaiting extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          /// Custom loading background painter
          RepeatingAnimationBuilder<double>(
            animatable: Tween(begin: 0, end: 1),
            duration: const Duration(seconds: 6),
            repeatMode: .restart,
            builder: (context, progress, child) {
              return CustomPaint(painter: LoadingPainter(progress));
            },
          ),

          /// Content
          const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: AppSpacings.paddingSmall,
            children: [
              BodyText.large(
                "Waiting for connection",
                textAlign: TextAlign.center,
              ),
              LabelText.section(
                "find this device on the mobile app",
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
