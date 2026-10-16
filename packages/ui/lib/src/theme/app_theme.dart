import 'package:flutter/material.dart';

import 'app_borders.dart';
import 'app_colors.dart';
import 'app_spacings.dart';
import 'app_text_styles.dart';

/// App-wide [ThemeData] wiring, shared by `desktop_client` and
/// `mobile_client`.
///
/// Merge history: the union of both apps' themes. Desktop contributed the
/// bundled-[AppTextStyles.fontFamily] default plus the `TextButton`
/// `overlayColor`; mobile contributed `cardTheme`, `outlinedButtonTheme`,
/// and `menuTheme`. Radii follow the merge rule (mobile wins), so buttons
/// and cards use [AppBorders.radiusLarge].
///
/// Tokens live in [AppColors], [AppTextStyles], [AppBorders], and
/// [AppSpacings]; widgets should read from the theme (`Theme.of(context)`)
/// or those token classes rather than hardcoding colors, fonts, or spacing.
abstract final class AppTheme {
  static ThemeData dark() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.dark(primary: AppColors.primary),
      scaffoldBackgroundColor: AppColors.surface,
      // Bundled Cantarell (see packages/ui/pubspec.yaml) becomes the default
      // everywhere, so individual TextStyles only set weight/size/spacing/color.
      fontFamily: AppTextStyles.fontFamily,
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppBorders.radiusLarge,
          side: AppBorders.cardBorderSide,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: AppBorders.cardSurface,
        textStyle: AppTextStyles.itemLabel,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: Colors.transparent,
        borderRadius: AppBorders.fieldRadius,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateOutlinedBorder.resolveWith(
            (_) =>
                RoundedRectangleBorder(borderRadius: AppBorders.radiusLarge),
          ),
          padding: WidgetStateProperty.resolveWith(
            (_) => EdgeInsets.symmetric(
              vertical: AppSpacings.paddingLarge,
              horizontal: AppSpacings.paddingLarge * 2,
            ),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateOutlinedBorder.resolveWith(
            (_) =>
                RoundedRectangleBorder(borderRadius: AppBorders.radiusLarge),
          ),
          padding: WidgetStateProperty.resolveWith(
            (_) => EdgeInsets.symmetric(
              vertical: AppSpacings.paddingXLarge,
              horizontal: AppSpacings.paddingXLarge + AppSpacings.paddingSmall,
            ),
          ),
          iconColor: WidgetStateColor.resolveWith((_) => AppColors.bodyText),
          side: WidgetStateBorderSide.resolveWith(
            (_) => BorderSide(
              width: 2.0,
              color: AppColors.border,
              strokeAlign: BorderSide.strokeAlignCenter,
            ),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          iconColor: WidgetStateColor.resolveWith((_) => AppColors.bodyText),
          overlayColor: WidgetStateColor.resolveWith(
            (_) => AppColors.surfaceBrighter,
          ),
          shape: WidgetStateOutlinedBorder.resolveWith(
            (_) =>
                RoundedRectangleBorder(borderRadius: AppBorders.radiusLarge),
          ),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStateColor.resolveWith(
            (_) => AppColors.surfaceBrighter,
          ),
          shape: WidgetStateOutlinedBorder.resolveWith(
            (_) => RoundedRectangleBorder(
              side: AppBorders.cardBorderSide,
              borderRadius: AppBorders.fieldRadius,
            ),
          ),
        ),
      ),
    );
  }

  static ThemeData get darkTheme => dark();
}
