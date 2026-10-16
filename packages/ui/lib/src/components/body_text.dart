import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';

/// Semantic body-text primitive. Replaces `Text(data, style:
/// AppTextStyles.body*)` at call sites so screens pick a variant instead of
/// reaching into the token class directly.
enum BodyTextVariant {
  /// [AppTextStyles.bodyMedium].
  medium,

  /// [AppTextStyles.bodyLarge].
  large,

  /// [AppTextStyles.bodyXLarge].
  xLarge,

  /// [AppTextStyles.displayLarge] (hero sizes, e.g. port number).
  display,

  /// [AppTextStyles.peerName] (connected peer-name rows).
  title,
}

class BodyText extends StatelessWidget {
  final String data;
  final BodyTextVariant variant;

  /// Overrides [TextStyle.color] on the variant style.
  final Color? color;

  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;

  const BodyText(
    this.data, {
    super.key,
    this.variant = BodyTextVariant.medium,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  });

  const BodyText.large(
    this.data, {
    super.key,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : variant = BodyTextVariant.large;

  const BodyText.xLarge(
    this.data, {
    super.key,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : variant = BodyTextVariant.xLarge;

  const BodyText.display(
    this.data, {
    super.key,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : variant = BodyTextVariant.display;

  const BodyText.title(
    this.data, {
    super.key,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : variant = BodyTextVariant.title;

  /// Resolves the [TextStyle] for [variant], before [color] is applied.
  static TextStyle styleOf(BodyTextVariant variant) {
    switch (variant) {
      case BodyTextVariant.medium:
        return AppTextStyles.bodyMedium;
      case BodyTextVariant.large:
        return AppTextStyles.bodyLarge;
      case BodyTextVariant.xLarge:
        return AppTextStyles.bodyXLarge;
      case BodyTextVariant.display:
        return AppTextStyles.displayLarge;
      case BodyTextVariant.title:
        return AppTextStyles.peerName;
    }
  }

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
