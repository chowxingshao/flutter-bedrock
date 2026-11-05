import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter/material.dart';

abstract final class AppBottomSheetTheme {
  static BottomSheetThemeData build(AppColors c) => BottomSheetThemeData(
    backgroundColor: c.surface,
    modalBackgroundColor: c.surface,
    modalBarrierColor: c.barrier,
    surfaceTintColor: Colors.transparent,
    elevation: AppElevation.modal,
    modalElevation: AppElevation.modal,
    showDragHandle: true,
    dragHandleColor: c.outline,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
    ),
  );
}
