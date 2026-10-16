import 'package:flutter/material.dart';

enum TooltipPosition { left, right, below, above }

class PositionedTooltip extends StatelessWidget {
  final String message;
  final TooltipPosition position;
  final Offset? offset;
  final Widget child;

  const new(
    this.message, {
    super.key,
    this.position = TooltipPosition.right,
    this.offset = Offset.zero,
    required this.child,
  });

  static Offset _positionDelegate(
    TooltipPositionContext context,
    TooltipPosition position,
  ) {
    switch (position) {
      case TooltipPosition.left:
        return Offset(
          context.target.dx -
              context.tooltipSize.width -
              context.targetSize.width / 2 -
              8.0,
          context.target.dy - (context.tooltipSize.height / 2),
        );
      case TooltipPosition.right:
        return Offset(
          context.target.dx + context.targetSize.width / 2 + 8.0,
          context.target.dy - (context.tooltipSize.height / 2),
        );
      case TooltipPosition.below:
        return Offset(
          context.target.dx - context.tooltipSize.width / 2,
          context.target.dy + context.tooltipSize.height + 4.0,
        );
      default:
        return Offset(
          context.target.dx - context.tooltipSize.width / 2,
          context.target.dy -
              context.tooltipSize.height / 2 -
              context.targetSize.height -
              8.0,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: message,
      waitDuration: Durations.medium1,
      positionDelegate: (ctx) => _positionDelegate(ctx, position),
      child: child,
    );
  }
}
