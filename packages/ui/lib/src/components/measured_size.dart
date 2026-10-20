import 'package:flutter/material.dart';

/// Reports its child's size after layout, and again whenever it changes
/// (e.g. window resize).
///
/// Replaces the hand-rolled `GlobalKey` + `addPostFrameCallback` pattern:
/// [onSize] is called with the new size only when it differs from the last
/// reported one, so calling `setState` from it settles after one rebuild.
///
/// The state measures `context.findRenderObject()`, which for a widget that
/// returns [child] directly resolves to the child's render object.
class MeasuredSize extends StatefulWidget {
  /// Called with the child's size after layout, when it changes.
  final ValueChanged<Size> onSize;

  final Widget child;

  const MeasuredSize({super.key, required this.onSize, required this.child});

  @override
  State<MeasuredSize> createState() => _MeasuredSizeState();
}

class _MeasuredSizeState extends State<MeasuredSize> {
  Size? _lastReported;

  void _measure() {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    if (renderObject.size == _lastReported) return;
    _lastReported = renderObject.size;
    widget.onSize(renderObject.size);
  }

  @override
  Widget build(BuildContext context) {
    // Re-check after every frame: covers the first layout and later resizes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measure();
    });
    return widget.child;
  }
}
