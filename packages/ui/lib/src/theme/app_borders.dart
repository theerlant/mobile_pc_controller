import 'package:flutter/material.dart';

import 'app_colors.dart';

/// App-wide borders, radii, and card/field decorations.
///
/// Merge history: `desktop_client` only had `cardRadius` (8) + `fieldRadius`
/// (6); `mobile_client` had `radiusLarge` (16) / `radiusMedium` (8) /
/// `fieldRadius` (6). Per the merge rule **mobile wins for radii**, so cards
/// and buttons use [radiusLarge] (16) and [cardRadius] is kept only as a
/// deprecated alias during migration.
///
/// Everything here is `const`-constructible, so decorations can be used in
/// `const` widgets. Note that `Border.all(...)` and
/// `BorderRadius.circular(...)` are *not* `const`-capable, which is why this
/// file spells them out via the const constructors
/// `Border.fromBorderSide` and `BorderRadius.all(Radius.circular(...))`.
///
/// To add a variant, copy one of the decorations below.
abstract final class AppBorders {
  // Radii ---------------------------------------------------------------

  static const BorderRadius radiusLarge = BorderRadius.all(
    Radius.circular(16.0),
  );

  static const BorderRadius radiusMedium = BorderRadius.all(
    Radius.circular(8.0),
  );

  static const BorderRadius radiusSmall = BorderRadius.all(
    Radius.circular(4.0),
  );

  static const BorderRadius fieldRadius = BorderRadius.all(
    Radius.circular(6.0),
  );

  /// Deprecated alias kept for migration; equals [radiusLarge] (mobile wins).
  @Deprecated('Use radiusLarge instead')
  static const BorderRadius cardRadius = radiusLarge;

  // Sides ---------------------------------------------------------------

  static const BorderSide cardBorderSide = BorderSide(
    color: AppColors.border,
    width: 2,
  );

  /// `Border.all` cannot be `const`; this identical border can.
  static const Border cardBorder = Border.fromBorderSide(cardBorderSide);

  // Decorations ---------------------------------------------------------

  /// Filled card (top card on the main screen).
  static const BoxDecoration cardSurface = BoxDecoration(
    borderRadius: radiusLarge,
    border: cardBorder,
    color: AppColors.surface,
  );

  static const BoxDecoration cardSurfaceDarker = BoxDecoration(
    borderRadius: radiusLarge,
    border: cardBorder,
    color: AppColors.surfaceDarker,
  );

  /// Outlined card with a transparent background (bottom card, side bar).
  static const BoxDecoration cardOutlined = BoxDecoration(
    borderRadius: radiusLarge,
    border: cardBorder,
  );

  /// Text-field container (device-name editor).
  static const BoxDecoration field = BoxDecoration(
    borderRadius: fieldRadius,
    border: cardBorder,
    color: AppColors.background,
  );
}
