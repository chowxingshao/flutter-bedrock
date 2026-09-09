import 'package:flutter/material.dart';

/// Whether an [AppBadge] is a plain status **dot** or a **number** pill.
enum AppBadgeType { dot, number }

/// A thin wrapper over Flutter's [Badge], so the badge is styled centrally by
/// `BadgeThemeData` (see `AppBadgeTheme`, colocated in `app_badge/`) rather than a bespoke
/// box — colour, text style, and dot/label sizes all live in the theme.
///
/// Config is exposed as plain fields ([type], [label], [show]) so a composing
/// widget can forward the whole badge in one param instead of re-declaring each;
/// [AppIcon] does exactly this (`AppIcon(..., badge: AppBadge(...))`) via [wrap].
///
/// ```dart
/// const AppBadge()                                   // a status dot
/// AppBadge(type: AppBadgeType.number, label: '3')    // a "3" pill
/// AppBadge.count(unread)                             // "99+" past 99, hidden at 0
/// ```
class AppBadge extends StatelessWidget {
  const AppBadge({
    this.type = AppBadgeType.dot,
    this.label,
    this.show = true,
    this.color,
    this.textColor,
    this.child,
    super.key,
  });

  /// A number badge from a [count]: renders `99+` above 99, and hides itself
  /// when [count] is `<= 0`.
  factory AppBadge.count(
    int count, {
    Color? color,
    Color? textColor,
    Widget? child,
    Key? key,
  }) => AppBadge(
    type: AppBadgeType.number,
    label: count > 99 ? '99+' : '$count',
    show: count > 0,
    color: color,
    textColor: textColor,
    key: key,
    child: child,
  );

  /// Dot vs number.
  final AppBadgeType type;

  /// Text shown for [AppBadgeType.number] (usually a count). Ignored for dots.
  final String? label;

  /// When false the badge renders nothing (just its [child]).
  final bool show;

  /// Per-instance fill override; defaults to `BadgeThemeData.backgroundColor`.
  final Color? color;

  /// Per-instance number-text override; defaults to `BadgeThemeData.textColor`.
  final Color? textColor;

  /// The widget the badge is attached to (Flutter's [Badge] overlays its
  /// top-end corner). `null` renders a standalone badge.
  final Widget? child;

  Widget? get _label =>
      (type == AppBadgeType.number && label != null) ? Text(label!) : null;

  Widget _render(Widget? child) => Badge(
    isLabelVisible: show,
    label: _label,
    backgroundColor: color,
    textColor: textColor,
    child: child,
  );

  /// Overlays this badge onto [child] — used by [AppIcon] to badge an icon.
  Widget wrap(Widget child) => _render(child);

  @override
  Widget build(BuildContext context) => _render(child);
}
