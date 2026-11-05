import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_design_tokens.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_size.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button_style.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';

export 'package:flutter_bedrock/shared/theme/enums/app_size.dart';

/// Emphasis of an [AppButton] (Figma `AppButton` · variant).
enum AppButtonVariant { filled, tonal, outlined, text }

/// The app's standard button: a semantic [tone] × [variant] × [size] × [shape]
/// matrix (Figma `AppButton`), a built-in [isLoading] spinner, and an optional
/// leading [icon].
///
/// Colours come from the shared [AppTone] — filled uses the tone's solid
/// `color`/`onColor`, tonal its soft `container`/`onContainer`, outlined/text its
/// `color` — so the button restyles centrally with the palette. Disabled (a null
/// [onPressed], or [isLoading]) falls back to the muted `disabled` tokens. For a
/// one-off colour, [backgroundColor] / [foregroundColor] override the tone.
///
/// When both [label] and [icon] are given they render via Material's
/// `*.icon` constructors (so the icon–label layout stays native); label-only and
/// icon-only are supported too, though an icon-only action is usually better as
/// an [AppIconButton].
///
/// Hugs its content; pass [fullWidth] (default `true`) to stretch to the parent.
///
/// ```dart
/// AppButton(label: 'Save', onPressed: _save)                       // filled primary, medium
/// AppButton(label: 'Delete', tone: AppTone.error, onPressed: _del) // filled error
/// AppButton(label: 'Add', icon: AppIcons.add, onPressed: _add)
/// AppButton(label: 'Cancel', variant: AppButtonVariant.text, onPressed: _pop)
/// ```
class AppButton extends StatelessWidget {
  const AppButton({
    this.label,
    this.onPressed,
    this.variant = AppButtonVariant.filled,
    this.tone = AppTone.primary,
    this.size = AppSize.medium,
    this.shape = AppShape.rounded,
    this.isLoading = false,
    this.icon,
    this.fullWidth = true,
    this.backgroundColor,
    this.foregroundColor,
    super.key,
  }) : assert(
         label != null || icon != null,
         'AppButton needs a label or icon.',
       );

  final String? label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;

  /// Semantic colour of the button (Figma `tone`). Defaults to [AppTone.primary].
  final AppTone tone;

  /// Size tier (Figma `size`). For a text button the heights below are the
  /// tap area; for filled/tonal/outlined they're the visible height: small
  /// 32 · medium 50 · large 68. Defaults to [AppSize.medium].
  final AppSize size;

  /// Corner treatment (Figma `shape`). Defaults to [AppShape.pill].
  final AppShape shape;

  final bool isLoading;
  final AppIconData? icon;

  /// Stretch to the parent's width. Defaults to `true`.
  final bool fullWidth;

  /// Optional per-instance fill override — wins over [tone] when set. Leave null
  /// to use the tone's colour.
  final Color? backgroundColor;

  /// Optional per-instance foreground (label/icon) override — wins over [tone]
  /// when set. Leave null to use the tone's colour.
  final Color? foregroundColor;

  // No resource token covers a spinner's stroke width — named locally.
  static const double _spinnerStrokeWidth = 2.5;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = isLoading ? null : onPressed;
    final iconSize = AppButtonStyle.specFor(size).iconSize;

    final tokens = AppDesignTokens.of(context);
    var style = AppButtonStyle.resolve(
      radius: tokens.radius,
      borderWidth: tokens.borderWidth,
      density: tokens.density,
      variant: variant,
      tone: tone,
      size: size,
      shape: shape,
      colors: context.appColors,
      texts: context.appText,
    );
    // Per-instance colour overrides win over the tone when set.
    if (backgroundColor != null || foregroundColor != null) {
      style = style.copyWith(
        backgroundColor: backgroundColor == null
            ? null
            : WidgetStatePropertyAll(backgroundColor),
        foregroundColor: foregroundColor == null
            ? null
            : WidgetStatePropertyAll(foregroundColor),
        iconColor: foregroundColor == null
            ? null
            : WidgetStatePropertyAll(foregroundColor),
        side: (variant == AppButtonVariant.outlined && foregroundColor != null)
            ? WidgetStatePropertyAll(BorderSide(color: foregroundColor!))
            : null,
      );
    }

    final iconWidget = icon == null ? null : AppIcon(icon!, size: iconSize);
    final labelText = label == null
        ? null
        : Text(label!, maxLines: 1, overflow: TextOverflow.ellipsis);

    // Use Material's `*.icon` constructors when there's both an icon and a label
    // (native icon–label layout); otherwise a single child (spinner while
    // loading, else the label or the lone icon).
    final useIconCtor = !isLoading && iconWidget != null && labelText != null;
    final plainChild = isLoading
        ? SizedBox.square(
            dimension: iconSize,
            child: const CircularProgressIndicator(
              strokeWidth: _spinnerStrokeWidth,
            ),
          )
        : (labelText ?? iconWidget!);

    return AppPressable(
      enabled: effectiveOnPressed != null,
      builder: (context, controller) {
        final button = switch (variant) {
          AppButtonVariant.filled || AppButtonVariant.tonal =>
            useIconCtor
                ? FilledButton.icon(
                    onPressed: effectiveOnPressed,
                    style: style,
                    statesController: controller,
                    icon: iconWidget,
                    label: labelText,
                  )
                : FilledButton(
                    onPressed: effectiveOnPressed,
                    style: style,
                    statesController: controller,
                    child: plainChild,
                  ),
          AppButtonVariant.outlined =>
            useIconCtor
                ? OutlinedButton.icon(
                    onPressed: effectiveOnPressed,
                    style: style,
                    statesController: controller,
                    icon: iconWidget,
                    label: labelText,
                  )
                : OutlinedButton(
                    onPressed: effectiveOnPressed,
                    style: style,
                    statesController: controller,
                    child: plainChild,
                  ),
          AppButtonVariant.text =>
            useIconCtor
                ? TextButton.icon(
                    onPressed: effectiveOnPressed,
                    style: style,
                    statesController: controller,
                    icon: iconWidget,
                    label: labelText,
                  )
                : TextButton(
                    onPressed: effectiveOnPressed,
                    style: style,
                    statesController: controller,
                    child: plainChild,
                  ),
        };

        return fullWidth
            ? SizedBox(width: double.infinity, child: button)
            : button;
      },
    );
  }
}
