import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

class AspectRatioLimiter extends StatefulWidget {
  const new({
    super.key,
    required this.min,
    required this.max,

    this.showBorder = false,

    required this.child,
  });

  final double min;
  final double max;

  final bool showBorder;

  final Widget child;

  @override
  State<AspectRatioLimiter> createState() => _AspectRatioLimiterState();
}

class _AspectRatioLimiterState extends State<AspectRatioLimiter>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    currentRatio = MediaQuery.sizeOf(context).aspectRatio;
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();

    final view = View.of(context);
    final size = view.physicalSize / view.devicePixelRatio;

    if (size.aspectRatio != currentRatio) {
      setState(() {
        currentRatio = size.aspectRatio;
      });
    }
  }

  double currentRatio = 0.0;

  @override
  Widget build(BuildContext context) {
    final double clampedRatio = clampDouble(
      currentRatio,
      widget.min,
      widget.max,
    );
    return AspectRatio(
      aspectRatio: clampedRatio,
      child: widget.showBorder
          ? Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.primary),
              ),
              child: widget.child,
            )
          : widget.child,
    );
  }
}
