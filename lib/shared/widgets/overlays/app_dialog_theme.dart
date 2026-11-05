import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter/material.dart';

/// Theme for centred Material dialogs — both system dialogs (e.g.
/// `showDatePicker`) and the app's own (`showAppConfirmDialog`,
/// `AppCustomDialog`, which render through `AppDialogLayout`). A soft,
/// elevated surface with a generous corner radius for a clean, modern look.
abstract final class AppDialogTheme {
  static DialogThemeData build(AppColors c, AppTextStyles t) => DialogThemeData(
    backgroundColor: c.surface,
    surfaceTintColor: Colors.transparent,
    elevation: AppElevation.modal,
    shadowColor: c.shadow,
    barrierColor: c.barrier,
    titleTextStyle: t.titleLarge,
    contentTextStyle: t.bodyLarge,
    alignment: Alignment.center,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.xl),
    ),
    insetPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.xl,
      vertical: AppSpacing.lg,
    ),
  );
}
