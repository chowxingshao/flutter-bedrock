import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_icon_size.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter/material.dart';

/// Central styling for Flutter's [Badge] (and the [AppBadge] wrapper): fill,
/// text colour/style, and the dot ([smallSize]) / label ([largeSize]) sizes.
///
/// Colocated with the widget (`app_badge/`); registered centrally in
/// `AppTheme.build`.
abstract final class AppBadgeTheme {
  static BadgeThemeData build(AppColors c, AppTextStyles t) => BadgeThemeData(
    backgroundColor: c.error,
    textColor: c.onError,
    textStyle: t.labelSmall.copyWith(
      color: c.onError,
      fontWeight: FontWeight.w700,
      height: 1,
    ),
    smallSize: AppSpacing.sm, // dot diameter
    largeSize: AppIconSize.sm, // labelled-badge height
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
  );
}
