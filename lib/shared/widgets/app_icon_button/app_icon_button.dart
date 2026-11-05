import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_button/app_icon_button_style.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';
import 'package:flutter/material.dart';

/// A circular icon-only button (Figma `AppIconButton`): the same
/// `variant × tone × size` matrix as [AppButton] minus the shape axis (it's
/// always round). Colours come from the shared [AppTone] exactly like
/// [AppButton] — filled uses `color`/`onColor`, tonal `container`/`onContainer`,
/// outlined/text `color` — and disabled falls back to the muted tokens.
///
/// Boxes: small 32 · medium 40 · large 48. Prefer this over a raw `IconButton`
/// for a toned, sized action; use [AppButton] when there's a text label.
///
/// ```dart
/// AppIconButton(icon: AppIcons.add, onPressed: _add)
/// AppIconButton(icon: AppIcons.delete, tone: AppTone.error,
///   variant: AppButtonVariant.tonal, onPressed: _remove)
/// ```
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.icon,
    this.onPressed,
    this.variant = AppButtonVariant.filled,
    this.tone = AppTone.primary,
    this.size = AppSize.medium,
    this.tooltip,
    this.foregroundColor,
    super.key,
  });

  final AppIconData icon;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppTone tone;
  final AppSize size;
  final String? tooltip;

  /// Optional per-instance glyph colour override — wins over [tone] when set.
  /// Leave null to use the tone's colour.
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final spec = AppIconButtonStyle.specFor(size);
    final style = AppIconButtonStyle.resolve(
      variant: variant,
      tone: tone,
      size: size,
      colors: context.appColors,
      texts: context.appText,
      foregroundColor: foregroundColor,
    );

    return AppPressable(
      intensity: AppPressIntensity.strong,
      enabled: onPressed != null,
      builder: (context, controller) => IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: AppIcon(icon, size: spec.icon),
        style: style,
        statesController: controller,
      ),
    );
  }
}
