import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_chart_color.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_size.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_border_width.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_icon_size.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_radius.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';

export 'package:flutter_bedrock/shared/theme/enums/app_size.dart';

/// A circular avatar showing the person's [name] initials on a coloured circle,
/// or their [imageUrl] photo when provided (it paints over the initials).
///
/// Figma `AppAvatar`: three [size]s and an optional [bordered] ring
/// (`type=Border`). The circle fill is resolved in this order: the explicit
/// [backgroundColor], else [chartColor] (a categorical [AppChartColor] tint),
/// else [tone] (a semantic [AppTone] — reserve this for when the colour itself
/// carries meaning, e.g. a status), else a stable [AppChartColor] picked from
/// [name] so a list reads as varied while each person keeps the same colour.
/// The foreground (initials) mirrors this: [foregroundColor], else [tone]'s
/// `onColor` when a tone was given, else `appColors.textPrimary`. When [onEdit]
/// is set, a small camera badge is overlaid bottom-right; when [selected] is
/// true, a tick badge is overlaid top-right (the two coexist — e.g. a
/// user-picker grid tile mid photo-edit).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    required this.name,
    this.imageUrl,
    this.size = AppSize.medium,
    this.bordered = false,
    this.tone,
    this.chartColor,
    this.backgroundColor,
    this.foregroundColor,
    this.onEdit,
    this.selected = false,
    super.key,
  });

  final String name;
  final String? imageUrl;

  /// One of the three Figma sizes.
  final AppSize size;

  /// Draws the faint `border` ring (Figma `type=Border`).
  final bool bordered;

  /// Explicit semantic background tone — use when the colour itself carries
  /// meaning (e.g. a status). Most avatars should leave this null and let
  /// [chartColor] (or the name-derived default) provide a purely decorative,
  /// varied colour instead.
  final AppTone? tone;

  /// Explicit categorical background tint; when null (and [tone] and
  /// [backgroundColor] are both null) it's derived from [name].
  final AppChartColor? chartColor;

  /// Raw background colour override — takes precedence over [chartColor] and
  /// [tone].
  final Color? backgroundColor;

  /// Raw foreground (initials) colour override — takes precedence over
  /// [tone]'s `onColor`.
  final Color? foregroundColor;

  /// Tapped via a camera badge to change the photo. `null` = no badge.
  final VoidCallback? onEdit;

  /// Shows a success-tinted tick badge top-right (e.g. a picked user in a
  /// multi-select grid).
  final bool selected;

  /// Diameter per tier (Figma `AppAvatar` · size): small 24 · medium 48 · large 64.
  double get _diameter => switch (size) {
    AppSize.small => AppIconSize.md,
    AppSize.medium => AppIconSize.xl,
    AppSize.large => AppIconSize.xxl,
  };

  /// Up to two uppercase initials (first + last word), or the first two letters
  /// of a single word. Falls back to "?".
  String get _initials {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      final p = parts.first;
      return (p.length <= 2 ? p : p.substring(0, 2)).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  /// A stable pick from [name] so each person keeps the same colour across
  /// the app when no explicit colour/tint is given.
  AppChartColor get _nameChartColor =>
      AppChartColor.values[name.hashCode.abs() % AppChartColor.values.length];

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final resolvedBackground =
        backgroundColor ??
        chartColor?.fill(colors) ??
        tone?.resolve(colors).color ??
        _nameChartColor.fill(colors);
    final resolvedForeground =
        foregroundColor ?? tone?.resolve(colors).onColor ?? colors.textPrimary;
    final url = imageUrl;
    final diameter = _diameter;
    // Inlined so `url` promotes to non-null for NetworkImage (no `!`).
    final imageProvider = (url != null && url.isNotEmpty)
        ? NetworkImage(url)
        : null;

    // Built on Material's CircleAvatar: [foregroundImage] paints over the
    // initials once loaded and falls back to them while loading / on error.
    Widget avatar = CircleAvatar(
      radius: diameter / 2,
      backgroundColor: resolvedBackground,
      foregroundImage: imageProvider,
      child: Text(
        _initials,
        style: TextStyle(
          color: resolvedForeground,
          // Initials scale with the circle (~40% of the diameter).
          fontSize: diameter * 0.4,
          fontWeight: FontWeight.w600,
          height: 1,
        ),
      ),
    );

    // The `type=Border` variant: a faint ring drawn on the circle's inner edge
    // (StrokeAlign.inside) so the footprint stays exactly [diameter].
    if (bordered) {
      avatar = DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: colors.border,
            width: AppBorderWidth.regular,
          ),
        ),
        child: avatar,
      );
    }

    if (onEdit == null && !selected) return avatar;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        if (onEdit != null)
          Positioned(
            right: -2,
            bottom: -2,
            child: Semantics(
              button: true,
              label: context.l10n.profileChangePhoto,
              child: AppPressable.ink(
                intensity: AppPressIntensity.strong,
                onTap: onEdit,
                customBorder: const CircleBorder(),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: colors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.background,
                      width: AppBorderWidth.thick,
                    ),
                  ),
                  child: AppIcon(
                    AppIcons.camera,
                    size: AppIconSize.xs,
                    color: colors.onPrimary,
                  ),
                ),
              ),
            ),
          ),
        if (selected)
          Positioned(
            top: -1,
            right: -3,
            // A tiny corner badge, deliberately smaller than any
            // AppIconWithContainer tier (which would dwarf a small avatar) —
            // hand-rolled to match the camera badge above.
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: colors.success,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: AppIcon(
                AppIcons.check,
                size: AppIconSize.xs,
                color: colors.onSuccess,
              ),
            ),
          ),
      ],
    );
  }
}
