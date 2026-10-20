import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

class ClientDiscoveryWaiting extends StatefulWidget {
  const new({super.key});

  @override
  State<ClientDiscoveryWaiting> createState() => _ClientDiscoveryWaitingState();
}

class _ClientDiscoveryWaitingState extends State<ClientDiscoveryWaiting> {
  Size _boxSize = Size.zero;

  Widget _loadingGradient() => Center(
    child: Transform.scale(
      scaleX: (_boxSize.width / 200) * 2.2,
      scaleY: _boxSize.height / 200 + 1.7,
      child: Opacity(
        opacity: 0.5,
        child: RepeatingAnimationBuilder<double>(
          animatable: Tween(begin: 0, end: 1),
          duration: const Duration(seconds: 6),
          repeatMode: .restart,
          builder: (context, progress, child) {
            return Transform.rotate(
              angle: progress * (math.pi * 2),
              child: CustomPaint(
                painter: LoadingPainter(
                  progress,
                  radius: 0.5,
                  circularness: 0.7,
                ),
                size: Size.square(200),
              ),
            );
          },
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return MeasuredSize(
      onSize: (size) => setState(() {
        _boxSize = size;
      }),
      child: AppCard(
        width: double.infinity,
        child: ClipRRect(
          borderRadius: AppBorders.radiusLarge,
          child: Stack(
            children: [
              /// Loading background
              _loadingGradient(),

              /// Content
              const ClientDiscoveryWaitingContent(),
            ],
          ),
        ),
      ),
    );
  }
}

class ClientDiscoveryWaitingContent extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: AppSpacings.paddingSmall,
        children: [
          const BodyText.large(
            "Looking for device to connect",
            textAlign: TextAlign.center,
          ),
          const LabelText.section(
            "ensure your desktop client is running",
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
