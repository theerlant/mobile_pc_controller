import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

class ConnectionWaiting extends StatefulWidget {
  const new({super.key});

  @override
  State<ConnectionWaiting> createState() => _ConnectionWaitingState();
}

class _ConnectionWaitingState extends State<ConnectionWaiting> {
  final GlobalKey _boxKey = GlobalKey();
  Size _boxSize = Size.zero;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final renderbox =
          _boxKey.currentContext?.findRenderObject() as RenderBox?;

      if (renderbox != null) {
        setState(() {
          _boxSize = renderbox.size;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      key: _boxKey,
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
    );
  }
}
