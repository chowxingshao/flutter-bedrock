import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_design_tokens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/utils/app_haptics.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_with_container/app_icon_with_container.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';

/// The card's surface treatment (Figma `AppCard` · Variant):
/// - [elevated] — surface + drop shadow, no border (default).
/// - [outlined] — surface + a visible outline, no shadow.
/// - [filled] — a filled tint, no shadow, no border.
enum AppCardVariant { elevated, outlined, filled }

/// A themed [Card] with consistent inner padding and an optional tap ripple.
///
/// The visual style (colour, radius, elevation) comes entirely from the card
/// theme and [variant] — this widget only adds composition and tap behaviour.
/// Build the card's content in [child]; compose a header inside it (a leading
/// [AppCardLeading], title/subtitle text, trailing widget) rather than passing
/// structured slots — this keeps the card free to lay out however the design
/// calls for.
///
/// For a tile-shaped card, [AppCardTile]'s matching loading placeholder is
/// `AppCardTileSkeleton` — give it the same regions and the skeleton reads
/// identically to the real card. A bespoke card's skeleton renders the real
/// card with sample data under a `Skeletonizer` instead (see e.g. the
/// meeting/event skeletons) — that way it can't drift from the real layout.
///
/// ```dart
/// AppCard(
///   child: Row(
///     children: [
///       AppCardLeading(AppIcons.announcement),
///       const SizedBox(width: AppSpacing.md),
///       Expanded(
///         child: Column(
///           crossAxisAlignment: CrossAxisAlignment.start,
///           children: [
///             Text('System maintenance', style: text.titleLarge),
///             Text('Jun 6', style: text.bodyLarge.copyWith(color: colors.textSecondary)),
///           ],
///         ),
///       ),
///     ],
///   ),
/// )
/// ```
class AppCard extends StatelessWidget {
  const AppCard({
    this.child,
    this.variant = AppCardVariant.outlined,
    this.onTap,
    this.onLongPress,
    this.backgroundColor,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    super.key,
  });

  /// The card's surface treatment. Defaults to [AppCardVariant.elevated].
  final AppCardVariant variant;

  /// The card's content.
  final Widget? child;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? backgroundColor;

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: padding,
      child: child ?? const SizedBox.shrink(),
    );

    final colors = context.appColors;
    // Surface treatment per variant (Figma): fill · elevation · border.
    final (double elevation, Color fill, BorderSide side) = switch (variant) {
      AppCardVariant.elevated => (
        AppElevation.high,
        backgroundColor ?? colors.surface,
        BorderSide.none,
      ),
      AppCardVariant.outlined => (
        AppElevation.none,
        backgroundColor ?? colors.surface,
        BorderSide(
          color: colors.border,
          width: AppDesignTokens.of(context).borderWidth,
        ),
      ),
      AppCardVariant.filled => (
        AppElevation.none,
        backgroundColor ?? colors.surfaceContainer,
        BorderSide.none,
      ),
    };

    Widget buildCard(WidgetStatesController? controller) => Card(
      color: fill,
      elevation: elevation,
      clipBehavior: Clip.antiAlias, // Rounds the ripple to the card's corners.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDesignTokens.of(context).radius),
        side: side,
      ),
      child: controller == null
          ? body
          : InkWell(
              statesController: controller,
              onTap: onTap,
              onLongPress: onLongPress == null
                  ? null
                  : () {
                      AppHaptics.longPress();
                      onLongPress!();
                    },
              borderRadius: BorderRadius.circular(
                AppDesignTokens.of(context).radius,
              ),
              enableFeedback: false,
              child: body,
            ),
    );

    if (onTap == null && onLongPress == null) return buildCard(null);

    // Wraps the *whole* Card (not just the inner InkWell) so the surface and
    // its shadow scale together, not just the ripple.
    return AppPressable(
      intensity: AppPressIntensity.subtle,
      builder: (context, controller) => buildCard(controller),
    );
  }
}

/// The leading badge for an [AppCard] header: an [AppIcon] that **always** sits
/// in a coloured container, so every card's leading icon reads as a consistent
/// badge (never a bare glyph). Mirrors [AppIcon]'s two sources — a Huge Icons
/// glyph or an image asset — but the [background] is not optional; it defaults
/// to `appColors.primaryContainer` with a `appColors.primary` tint.
///
/// ```dart
/// const AppCardLeading(AppIcons.announcement)
/// AppCardLeading(AppIcons.calendar, color: c.info, background: c.infoContainer)
/// ```
class AppCardLeading extends StatelessWidget {
  /// Renders an [AppIconData] from the [AppIcons] or [AppImages] catalog.
  const AppCardLeading(
    this.icon, {
    this.color,
    this.background,
    this.shape = AppIconShape.rounded,
    super.key,
  });

  /// The glyph or image this leading badge renders.
  final AppIconData icon;

  /// Icon tint. Defaults to `appColors.primary` for glyphs; for images, `null`
  /// leaves full-colour art untinted.
  final Color? color;

  /// The badge fill — **always applied**. Defaults to
  /// `appColors.primaryContainer`.
  final Color? background;

  /// Badge shape — [AppIconShape.circle] (default) or [AppIconShape.rounded].
  final AppIconShape shape;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final fill = background ?? colors.surfaceContainer;
    // Images stay untinted unless the caller explicitly asks (no forced
    // default) - only glyphs default to a tint, otherwise a bundled
    // illustration flattens into a silhouette.
    final tint = icon is AppImageData ? color : (color ?? colors.textPrimary);
    return AppIconWithContainer(
      icon: AppIcon(icon, color: tint),
      background: fill,
      shape: shape,
    );
  }
}
