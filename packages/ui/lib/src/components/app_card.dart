import 'package:flutter/material.dart';

import '../theme/app_borders.dart';
import '../theme/app_spacings.dart';

/// Card container primitive. Replaces the repeated
/// `Container(decoration: AppBorders.card*, padding: ...)` boilerplate.
///
/// Clipping is the caller's job (wrap in [ClipRRect] when the child can
/// paint outside the rounded corners, e.g. scrollables).
enum AppCardVariant {
  /// [AppBorders.cardSurface].
  filled,

  /// [AppBorders.cardSurfaceDarker].
  darker,

  /// [AppBorders.cardOutlined].
  outlined,
}

class AppCard extends StatelessWidget {
  final Widget child;
  final AppCardVariant variant;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;

  const AppCard({
    super.key,
    required this.child,
    this.variant = AppCardVariant.filled,
    this.padding,
    this.width,
    this.height,
  });

  /// Filled card with the standard large padding.
  const AppCard.padded({
    super.key,
    required this.child,
    this.variant = AppCardVariant.filled,
    this.width,
    this.height,
  }) : padding = AppSpacings.edgeInsetsLarge;

  static BoxDecoration decorationOf(AppCardVariant variant) {
    switch (variant) {
      case AppCardVariant.filled:
        return AppBorders.cardSurface;
      case AppCardVariant.darker:
        return AppBorders.cardSurfaceDarker;
      case AppCardVariant.outlined:
        return AppBorders.cardOutlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: padding,
      decoration: decorationOf(variant),
      child: child,
    );
  }
}
