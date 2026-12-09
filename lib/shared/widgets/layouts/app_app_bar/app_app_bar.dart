import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_icon_size.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_badge/app_badge.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_with_container/app_icon_with_container.dart';
import 'package:flutter_bedrock/shared/widgets/app_menu/app_menu.dart';

/// A trailing action in an [AppAppBar] — either a single icon button, or (via
/// [AppBarAction.menu]) an overflow trigger that opens an [AppMenu] of
/// [AppMenuItem]s. Use the latter once a screen would otherwise need more than
/// one or two icon buttons — see [AppMenu]'s own Edit/Delete example.
class AppBarAction {
  const AppBarAction({
    required this.icon,
    required this.onPressed,
    this.label,
    this.tooltip,
    this.badgeCount,
    this.key,
  }) : items = null;

  /// An overflow "more" action: taps open an [AppMenu] of [items] instead of
  /// firing a single callback directly.
  const AppBarAction.menu({required this.items, this.tooltip, this.key})
    : icon = AppIcons.moreOptions,
      onPressed = null,
      label = null,
      badgeCount = null;

  final AppIconData icon;
  final VoidCallback? onPressed;
  final String? label; // accessibility label, doubles as tooltip fallback
  final String? tooltip;

  /// A count badge on the action's icon (e.g. unread notifications). Null or
  /// `<= 0` shows no badge; counts above 99 render as `99+`.
  final int? badgeCount;

  /// Set only by [AppBarAction.menu] — when non-null, the action renders as an
  /// overflow trigger opening these items instead of calling [onPressed].
  final List<AppMenuItem>? items;

  /// Key of the rendered button, so a test can find this action even when
  /// its tooltip repeats elsewhere on screen.
  final Key? key;
}

/// The app's top bar (Figma `AppTopBar`). Implements [PreferredSizeWidget] so it
/// drops into `Scaffold.appBar`.
///
/// Two layouts (Figma variants):
/// - **Default** — `[back]  Title / Subtitle (left)  [actions]`.
/// - **centerTitle** — `[back]  Title (centred)  [actions]` (when [centerTitle]
///   is true and there's no [subtitle]).
///
/// **Leading:** pass any [leading]; else a back button shows when the route can
/// pop, or when [onBack] is set, and nothing otherwise (e.g. a top-level shell
/// tab).
class AppAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AppAppBar({
    this.backgroundColor,
    this.title,
    this.subtitle,
    this.titleWidget,
    this.actions,
    this.leading,
    this.bottom,
    this.centerTitle = true,
    this.automaticallyImplyLeading = true,
    this.onBack,
    super.key,
  });

  final Color? backgroundColor;
  final String? title;

  /// Secondary line under [title] (Figma Default variant). Forces a left-aligned
  /// title stack (a subtitle can't be centred).
  final String? subtitle;

  /// A custom title widget rendered in place of [title]/[subtitle] (e.g. an
  /// avatar beside the name for a chat header). Takes precedence.
  final Widget? titleWidget;

  final List<AppBarAction>? actions;

  /// A custom leading widget. When null, a back button shows if the route can
  /// pop (and [automaticallyImplyLeading] is true).
  final Widget? leading;

  final PreferredSizeWidget? bottom;
  final bool centerTitle;
  final bool automaticallyImplyLeading;

  /// Where back goes when the route has nothing beneath it to pop to - e.g. a
  /// page opened by a deep link, which replaces the whole stack. When set, the
  /// back button shows even then. A tap still offers the pop to the route
  /// first, so a `PopScope` (an unsaved-changes guard) can ask; [onBack] runs
  /// only when nothing handled it.
  final VoidCallback? onBack;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final actionButtons = actions
        ?.map<Widget>((a) => _AppActionButton(key: a.key, action: a))
        .toList();
    final leadingWidget = _resolveLeading(context);
    // A subtitle can't be centred, so a title stack is always left-aligned.
    final hasSubtitle = subtitle != null && titleWidget == null;

    return AppBar(
      backgroundColor: backgroundColor,
      title: titleWidget ?? _title(context),
      centerTitle: centerTitle && !hasSubtitle,
      // Inset the leading + actions from the screen edges by the body's page
      // padding, so the buttons don't hug the edges. Must fit
      // _AppBarIconButton's AppSize.large box (AppIconSize.xxl) or the
      // leading button gets squeezed narrower than the trailing ones.
      leadingWidth: AppIconSize.xxl + AppSpacing.md,
      leading: leadingWidget == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: AppSpacing.md),
              child: leadingWidget,
            ),
      automaticallyImplyLeading: false,
      actions: actionButtons == null
          ? null
          : [...actionButtons, const SizedBox(width: AppSpacing.md)],
      bottom: bottom,
    );
  }

  Widget? _title(BuildContext context) {
    if (title == null) return null;
    // Plain title inherits AppBarTheme.titleTextStyle.
    if (subtitle == null) {
      return Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    final text = context.appText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(
          subtitle!,
          style: text.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  /// The custom [leading] if given; otherwise a back button when the route is
  /// dismissible or has an [onBack] fallback, or nothing on a top-level shell
  /// tab.
  Widget? _resolveLeading(BuildContext context) {
    if (leading != null) return leading;
    if (!automaticallyImplyLeading) return null;
    final parentRoute = ModalRoute.of(context);
    if ((parentRoute?.impliesAppBarDismissal ?? false) || onBack != null) {
      return _AppBackButton(onBack: onBack);
    }
    return null;
  }
}

/// A circular-container icon button used for the app bar's back/menu/action
/// controls (Figma: a grey circle behind each icon).
class _AppBarIconButton extends StatelessWidget {
  const _AppBarIconButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.badgeCount,
  });

  final AppIconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final count = badgeCount;
    final button = AppIconWithContainer(
      icon: AppIcon(
        icon,
        color: colors.textPrimary,
        badge: count != null && count != 0 ? AppBadge.count(count) : null,
      ),
      background: colors.secondaryContainer,
      size: AppSize.large,
    );

    // A raw IconButton, not AppIconButton: the visual is fully owned by
    // AppIconWithContainer above (circle, size, colour, badge) — IconButton
    // here is only the tap target/ripple, with none of AppIconButton's
    // tone/variant styling applying.
    return IconButton(
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      tooltip: tooltip,
      icon: button,
    );
  }
}

class _AppBackButton extends StatelessWidget {
  const _AppBackButton({this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => _AppBarIconButton(
    icon: AppIcons.back,
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    onPressed: () async {
      // True when the route popped or a PopScope took the attempt.
      final handled = await Navigator.maybePop(context);
      if (!handled) onBack?.call();
    },
  );
}

class _AppActionButton extends StatelessWidget {
  const _AppActionButton({required this.action, super.key});

  final AppBarAction action;

  @override
  Widget build(BuildContext context) {
    final items = action.items;
    if (items != null) {
      return AppMenu(
        items: items,
        builder: (context, open) => _AppBarIconButton(
          icon: action.icon,
          onPressed: open,
          tooltip:
              action.tooltip ??
              MaterialLocalizations.of(context).showMenuTooltip,
        ),
      );
    }
    return _AppBarIconButton(
      icon: action.icon,
      onPressed: action.onPressed,
      tooltip: action.tooltip ?? action.label,
      badgeCount: action.badgeCount,
    );
  }
}
