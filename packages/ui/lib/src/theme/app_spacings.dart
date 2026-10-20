import 'package:flutter/material.dart';

/// App-wide spacing tokens.
///
/// Merge history: the base steps (`4 / 8 / 16 / 20`) were identical in both
/// apps; the extra steps below (`paddingRegular`, `gapTiny`, `gapSmall`, and
/// the symmetric insets) are the union of what each app already used.
abstract final class AppSpacings {
  // == Double sizes
  static const double paddingSmall = 4.0;
  static const double paddingMedium = 8.0;

  /// Screen padding and top-level column spacing (`EdgeInsets.all(12.0)`).
  static const double paddingRegular = 12.0;

  static const double paddingLarge = 16.0;
  static const double paddingXLarge = 20.0;

  /// Inner-column spacing in the device card (`spacing: 2.0`).
  static const double gapTiny = 2.0;

  /// Tight inner spacing (e.g. network-interface entry column, `6.0`).
  static const double gapSmall = 6.0;

  // == Edge insets
  static const edgeInsetsXLarge = EdgeInsets.all(paddingXLarge);
  static const edgeInsetsLarge = EdgeInsets.all(paddingLarge);
  static const edgeInsetsRegular = EdgeInsets.all(paddingRegular);
  static const edgeInsetsMedium = EdgeInsets.all(paddingMedium);
  static const edgeInsetsSmall = EdgeInsets.all(paddingSmall);

  static const edgeInsetsSymmetricWideMedium = EdgeInsets.symmetric(
    vertical: paddingMedium,
    horizontal: paddingLarge,
  );

  static const edgeInsetsSymmetricTallLarge = EdgeInsets.symmetric(
    vertical: paddingXLarge,
    horizontal: paddingLarge,
  );

  /// Device-name editor field padding (`vertical: 8.0, horizontal: 12.0`).
  static const edgeInsetsSymmetricMediumRegular = EdgeInsets.symmetric(
    vertical: paddingMedium,
    horizontal: paddingRegular,
  );
}
