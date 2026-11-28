import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';

/// Semantic label-text primitive. Replaces `Text(data, style:
/// AppTextStyles.sectionLabel | AppTextStyles.itemLabel)` at call sites.
///
/// Both variants are `const`-constructible (bundled `Cantarell`), so prefer
/// `const LabelText.section(...)` / `const LabelText.item(...)` where the
/// string is a literal.
enum LabelTextVariant {
  /// [AppTextStyles.sectionLabel] (uppercase card/section headings).
  section,

  /// [AppTextStyles.itemLabel] (muted per-item labels).
  item,

  /// [AppTextStyles.detailLabel]
  detail,
}

class LabelText extends StatelessWidget {
  final String data;
  final LabelTextVariant variant;

  /// Overrides [TextStyle.color] on the variant style.
  final Color? color;

  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;

  const LabelText(
    this.data, {
    super.key,
    this.variant = LabelTextVariant.item,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  });

  const LabelText.section(
    this.data, {
    super.key,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : variant = LabelTextVariant.section;

  const LabelText.item(
    this.data, {
    super.key,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : variant = LabelTextVariant.item;

  const LabelText.detail(
    this.data, {
    super.key,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : variant = LabelTextVariant.detail;

  /// Resolves the [TextStyle] for [variant], before [color] is applied.
  static TextStyle styleOf(LabelTextVariant variant) => switch (variant) {
    .section => AppTextStyles.sectionLabel,
    .item => AppTextStyles.itemLabel,
    .detail => AppTextStyles.detailLabel,
  };

  @override
  Widget build(BuildContext context) {
    return Text(
      data,
      style: styleOf(variant).copyWith(color: color),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
    );
  }
}
