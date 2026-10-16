import 'package:flutter/material.dart';

/// App-wide color tokens, shared by `desktop_client` and `mobile_client`.
///
/// Merge history: both apps previously carried an identical copy of this file
/// except for [primary]. Per the merge rule the **desktop** value wins, so
/// the shared primary is the desktop blue, not the mobile orange.
///
/// Add a new color as a `static const` here, then reference it from
/// [AppTheme], decorations, and widgets instead of inlining
/// `Color(...)` / `Colors.xxx` at call sites.
abstract final class AppColors {
  /// Default page background.
  static const Color surfaceDarker = Color.fromARGB(255, 3, 20, 20);

  /// Filled card background (top card on the main screen).
  static const Color surface = Color.fromARGB(255, 5, 35, 37);

  /// Recessed variant, darker than [surfaceDarker] and [surface].
  ///
  /// Luminance ordering: `surfaceDarker < background < surface
  /// < surfaceBrighter`.
  static const Color background = Color(0xFF001A1C);

  /// Elevated variant, brighter than [surface] (and [surfaceDarker]).
  static const Color surfaceBrighter = Color.fromARGB(255, 12, 45, 48);

  /// Borders and dividers on dark surfaces.
  ///
  /// Written as hex for readability; identical to the previous
  /// `Color.fromARGB(255, 0, 59, 63)`.
  static const Color border = Color(0xFF003B3F);

  /// Primary accent used in the dark [ColorScheme].
  ///
  /// Merge rule: desktop value wins
  /// (`Color.fromARGB(255, 29, 98, 126)`); the old mobile value was
  /// `Color.fromARGB(255, 177, 79, 14)`.
  static const Color primary = Color.fromARGB(255, 29, 98, 126);

  /// Muted label text on dark surfaces.
  ///
  /// Identical to the previous `Color.fromARGB(255, 188, 217, 219)`.
  static const Color labelText = Color.fromARGB(255, 199, 226, 228);

  static const Color bodyText = Color.fromARGB(255, 232, 244, 245);

  /// Hover/focus overlay for clickable rows (white at ~10% opacity).
  static const Color hover = Color.fromARGB(10, 255, 255, 255);

  /// Success / confirmation actions.
  static const Color success = Colors.green;

  /// Errors and destructive actions.
  static const Color danger = Colors.red;
}
