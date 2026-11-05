import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';

enum _AppSettingsRowKind { info, navigation, action }

/// One row inside an `AppInfoCard`. Three factories cover the merged
/// Profile screen's row shapes — there is deliberately no toggle variant (the
/// Settings "Notifications" group is dropped; see the plan's D3):
///
/// * [AppSettingsRow.info] — a read-only `icon + label/value` pair (e.g. Email).
/// * [AppSettingsRow.navigation] — `icon? + label + value? + chevron`, tapping
///   through to another screen or sheet.
/// * [AppSettingsRow.action] — a bare, tone-coloured label with no chevron
///   (e.g. Sign out).
class AppSettingsRow extends StatelessWidget {
  const AppSettingsRow._({
    required _AppSettingsRowKind kind,
    required EdgeInsetsGeometry padding,
    required this.label,
    this.icon,
    this.value,
    this.trailing,
    this.onTap,
    this.tone = AppTone.error,
  }) : _kind = kind,
       _padding = padding;

  /// Figma py 12 — doesn't land on the `AppSpacing` scale.
  factory AppSettingsRow.info({
    required AppIconData icon,
    required String label,
    required String value,
  }) => AppSettingsRow._(
    kind: _AppSettingsRowKind.info,
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 4),
    icon: icon,
    label: label,
    value: value,
  );

  /// Figma py 14 — doesn't land on the `AppSpacing` scale.
  factory AppSettingsRow.navigation({
    required String label,
    required VoidCallback onTap,
    AppIconData? icon,
    String? value,
    Widget? trailing,
  }) => AppSettingsRow._(
    kind: _AppSettingsRowKind.navigation,
    padding: const EdgeInsets.symmetric(vertical: 14),
    icon: icon,
    label: label,
    value: value,
    trailing: trailing,
    onTap: onTap,
  );

  factory AppSettingsRow.action({
    required String label,
    required VoidCallback onTap,
    AppTone tone = AppTone.error,
  }) => AppSettingsRow._(
    kind: _AppSettingsRowKind.action,
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 4),
    label: label,
    onTap: onTap,
    tone: tone,
  );

  final _AppSettingsRowKind _kind;
  final EdgeInsetsGeometry _padding;
  final AppIconData? icon;
  final String label;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = context.appText;

    if (_kind == _AppSettingsRowKind.action) {
      final accent = tone.resolve(colors).color;
      return AppPressable.ink(
        intensity: AppPressIntensity.moderate,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: _padding,
          child: Text(label, style: text.bodyLarge.copyWith(color: accent)),
        ),
      );
    }

    if (_kind == _AppSettingsRowKind.info) {
      return Padding(
        padding: _padding,
        child: Row(
          children: [
            AppIcon(icon!, size: AppIconSize.sm, color: colors.textSecondary),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: text.labelSmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  Text(value!, style: text.bodyLarge),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // navigation
    return AppPressable.ink(
      intensity: AppPressIntensity.moderate,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: _padding,
        child: Row(
          children: [
            if (icon != null) ...[
              AppIcon(icon!, size: AppIconSize.sm, color: colors.textPrimary),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Text(
                label,
                style: text.bodyLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.sm),
                child: Text(
                  value!,
                  style: text.bodyMedium.copyWith(color: colors.textSecondary),
                ),
              ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              trailing!,
            ],
            const SizedBox(width: AppSpacing.sm),
            AppIcon(
              AppIcons.forward,
              size: AppIconSize.sm,
              color: colors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
