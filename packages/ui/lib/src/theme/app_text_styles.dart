import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// App-wide text styles, shared by `desktop_client` and `mobile_client`.
///
/// Merge history: desktop defined `Cantarell` label styles as `static const`
/// (bundled font) with `SpaceGrotesk` body styles at 18 / 22 / 28; mobile
/// resolved everything at runtime via `google_fonts` with body styles at
/// 16 / 18 / 20 and its own `deviceName` (SpaceGrotesk w500 18).
///
/// The merged scale below keeps:
/// - `sectionLabel` / `itemLabel` as `static const` (bundled `Cantarell`,
///   so they stay usable in `const` widgets). `itemLabel` takes the explicit
///   `14.0` size mobile already used; the odd `letterSpacing: -1.0` from
///   mobile's `sectionLabel` is dropped.
/// - `deviceName` (+ [deviceNameStrut]) as the large `Cantarell` editor style
///   from desktop (24).
/// - mobile's old `deviceName` preserved exactly as [peerName] (peer-name
///   rows), so no call site changes appearance.
/// - the body scale at the mobile sizes (16 / 18 / 20), which fit both
///   small and large screens; desktop's old 28 hero size is preserved as
///   [displayLarge].
///
/// Conventions:
/// - Styles using the bundled `Cantarell` font are `static const`, so they
///   can be used in `const` widgets.
/// - Styles using a runtime-loaded font are `static` getters instead:
///   `GoogleFonts` resolves at runtime and can never be `const`.
/// - Prefer [BodyText] / [LabelText] over inlining `Text(style: ...)` in
///   widgets. To add a style, copy one line below and tweak it.
/// - The font family itself lives in [fontFamily] (+ [AppTheme]), so a
///   future font swap touches one place.
abstract final class AppTextStyles {
  /// Bundled font family (declared in `packages/ui/pubspec.yaml`).
  static const String fontFamily = 'Cantarell';

  static TextStyle get sectionLabel => GoogleFonts.cantarell(
    fontWeight: FontWeight.bold,
    color: AppColors.labelText,
    fontSize: 16.0,
  );

  static TextStyle get itemLabel => GoogleFonts.cantarell(
    fontWeight: FontWeight.bold,
    color: AppColors.labelText,
    fontSize: 14.0,
    letterSpacing: 0.5,
  );

  static TextStyle get detailLabel => GoogleFonts.cantarell(
    fontWeight: FontWeight.bold,
    color: AppColors.labelText,
    fontSize: 13.0,
    letterSpacing: 0.4,
  );

  static TextStyle get deviceName => GoogleFonts.cantarell(fontSize: 24.0);

  static StrutStyle get deviceNameStrut => StrutStyle.fromTextStyle(deviceName);

  /// Connected peer name rows (mobile's old `deviceName`, renamed to avoid
  /// clashing with the large editor style above): `SpaceGrotesk` w500 `18.0`.
  static TextStyle get peerName => GoogleFonts.spaceGrotesk(
    fontWeight: FontWeight.w500,
    fontSize: 18.0,
    color: AppColors.bodyText,
  );

  static TextStyle get bodyMedium => GoogleFonts.spaceGrotesk(
    fontWeight: FontWeight.bold,
    color: AppColors.bodyText,
    fontSize: 16.0,
    letterSpacing: 1.0,
  );

  static TextStyle get bodyLarge => GoogleFonts.spaceGrotesk(
    fontWeight: FontWeight.bold,
    color: AppColors.bodyText,
    fontSize: 18.0,
  );

  static TextStyle get bodyXLarge => GoogleFonts.spaceGrotesk(
    fontWeight: FontWeight.w700,
    fontSize: 20.0,
    letterSpacing: 2.0,
    color: AppColors.bodyText,
  );

  /// Hero display size (desktop's old `bodyXLarge`, 28).
  static TextStyle get displayLarge => GoogleFonts.spaceGrotesk(
    fontWeight: FontWeight.w700,
    fontSize: 28.0,
    letterSpacing: 2.0,
    color: AppColors.bodyText,
  );

  /// Fallback error text (e.g. missing provider).
  static const TextStyle error = TextStyle(color: AppColors.danger);
}
