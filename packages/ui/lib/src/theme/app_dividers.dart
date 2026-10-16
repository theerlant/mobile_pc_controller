import 'package:flutter/material.dart';

import 'app_colors.dart';

/// App-wide dividers.
///
/// [Divider] and [VerticalDivider] both have `const` constructors, so shared
/// instances live here and are reused as `const` widgets. To add a variant
/// (e.g. a thicker section divider), add another `static const` below.
abstract final class AppDividers {
  static const Divider horizontal = Divider(
    color: AppColors.border,
    thickness: 1,
    height: 1,
  );

  static const VerticalDivider vertical = VerticalDivider(
    color: AppColors.border,
    thickness: 1,
    width: 1,
  );

  static const Divider entry = Divider(
    color: AppColors.border,
    thickness: 1,
    height: 1,
  );
}
