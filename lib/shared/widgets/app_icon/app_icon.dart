import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/widgets/app_badge/app_badge.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon_data.dart';
import 'package:hugeicons/hugeicons.dart';

export 'package:flutter_bedrock/shared/widgets/app_icon/app_icon_data.dart'
    show AppGlyphData, AppIconData, AppImageData;

/// The shape of the container drawn by [AppIconWithContainer].
enum AppIconShape {
  /// A circular container (the default when a container is shown).
  circle,

  /// A rounded-rectangle container (radius from `radius`).
  rounded,
}

/// The single approved way to render an icon in the app.
///
/// Takes an [AppIconData] — always a name from the [AppIcons] or [AppImages]
/// catalog (`AppIcon(AppIcons.home)`, `AppIcon(AppImages.empty)`), never a raw
/// `HugeIcons.*` glyph or a literal asset path. The catalog entry already
/// says which of the two sources it is:
///
/// * **Huge Icons glyph** ([AppGlyphData]) — wraps `HugeIcon` so every glyph
///   shares one rendering path.
/// * **Image asset** ([AppImageData]) — renders a bundled image sized like a
///   glyph. Pass [color] to tint a monochrome image.
///
/// **Notification badge:** pass an [AppBadge] via [badge] to overlay a dot or
/// number bubble at the top-right corner —
/// `AppIcon(AppIcons.notification, badge: AppBadge.count(unread))`.
///
/// **Container:** to wrap an icon in a decorated box (tinted/outlined chip or
/// avatar-style tile), compose with [AppIconWithContainer] —
/// `AppIconWithContainer(icon: AppIcon(...), background: ...)`.
///
/// Material's `Icon` / `Icons` and Font Awesome's `FaIcon` / `FontAwesomeIcons`
/// are banned project-wide — always reach for [AppIcon]. Enforcement:
/// `dart run tool/check_material_icons.dart` (wired into CI / pre-commit).
///
/// ```dart
/// const AppIcon(AppIcons.home)
/// AppIcon(AppIcons.notification, size: 20, color: context.appColors.primary)
/// AppIcon(AppImages.empty, size: 24)
/// AppIcon(AppIcons.notification, badge: const AppBadge()) // status dot
/// ```
class AppIcon extends StatelessWidget {
  /// Renders an [AppIconData] from the [AppIcons] or [AppImages] catalog.
  const AppIcon(
    this.icon, {
    this.size,
    this.color,
    this.strokeWidth,
    this.semanticLabel,
    this.badge,
    super.key,
  });

  /// The glyph or image this icon renders.
  final AppIconData icon;

  /// Logical pixel size of the icon. Defaults to the ambient [IconTheme] size.
  final double? size;

  /// Icon colour. For glyphs, defaults to the ambient [IconTheme] colour; for
  /// images, tints a monochrome asset (omit for full-colour art).
  final Color? color;

  /// Stroke width for Huge Icons glyphs. `null` keeps the built-in weight (1.5).
  /// Ignored for image assets.
  final double? strokeWidth;

  /// Optional accessibility label announced by screen readers.
  final String? semanticLabel;

  /// A badge (dot or number) overlaid at the icon's top-right. `null` = none.
  final AppBadge? badge;

  @override
  Widget build(BuildContext context) {
    final Widget rendered = switch (icon) {
      AppGlyphData(:final glyph) => HugeIcon(
        icon: glyph,
        size: size,
        color: color,
        strokeWidth: strokeWidth,
      ),
      AppImageData(:final asset) => Image.asset(
        asset,
        width: size ?? IconTheme.of(context).size ?? 24.0,
        height: size ?? IconTheme.of(context).size ?? 24.0,
        color: color,
        fit: BoxFit.contain,
      ),
    };

    var result = rendered;

    // Overlay the badge via Flutter's Badge — it positions itself at the
    // icon's top-end corner.
    if (badge != null) result = badge!.wrap(result);

    final label = semanticLabel;
    if (label == null) return result;
    return Semantics(label: label, child: result);
  }
}
