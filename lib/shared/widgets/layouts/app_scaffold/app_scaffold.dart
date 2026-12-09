import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/navigation/push_back_controller.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_radius.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_scale.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_offline_banner.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_app_bar/app_app_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:motor/motor.dart';

/// The standard page layout for feature screens: a [Scaffold] with consistent
/// page padding, an optional [SafeArea], and a simple fixed [AppAppBar] built
/// from [title]/[actions] (centred title, back button when the route can pop).
///
/// **Feature screens should use this** instead of a bare `Scaffold`, unless the
/// screen needs a bespoke layout (e.g. the auth flow uses `AuthScaffold`, or the
/// home dashboard sets `padding: EdgeInsets.zero` for its custom header). Pass a
/// fully custom [appBar] to override the default one; pass no [title]/[actions]
/// (and no [appBar]) for a screen with its own in-body header.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    required this.body,
    this.title,
    this.titleWidget,
    this.subtitle,
    this.actions,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.bottomSheet,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.safeArea = true,
    this.centerTitle = true,
    this.appBar,
    this.appBarBottom,
    this.backgroundColor,
    this.backgroundGradient,
    this.resizeToAvoidBottomInset,
    this.scrollToTop = true,
    this.showOfflineBanner = true,
    this.onBack,
    super.key,
  });

  final Widget body;
  final String? title;

  /// A custom title widget for the default app bar, rendered in place of [title]
  /// (e.g. an avatar beside a name). Takes precedence over [title]. Ignored when
  /// a fully custom [appBar] is supplied.
  final Widget? titleWidget;

  /// Secondary line under the title in the default app bar (Figma `AppTopBar`
  /// Default variant). Ignored when a fully custom [appBar] is supplied.
  final String? subtitle;

  final List<AppBarAction>? actions;

  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;

  /// A sticky footer pinned to the bottom of the screen (e.g. form action
  /// buttons). Rendered in the [Scaffold.bottomNavigationBar] slot — which
  /// *reserves* layout space — so it never overlaps the body content, unlike
  /// [Scaffold.bottomSheet].
  final Widget? bottomSheet;
  final EdgeInsetsGeometry padding;
  final bool safeArea;

  /// Centre the default app bar's title/[titleWidget] (Material default). Set
  /// `false` for a left-aligned title — e.g. a custom greeting row. Ignored when
  /// a fully custom [appBar] is supplied.
  final bool centerTitle;

  /// Provide a fully custom app bar; otherwise a default [AppAppBar] is built
  /// from [title]/[actions] (when either is set).
  final PreferredSizeWidget? appBar;

  /// A widget pinned below the app-bar title (the [AppBar.bottom] slot) — e.g. a
  /// `TabBar`, a filter/segmented row, or a search field. Must be a
  /// [PreferredSizeWidget] (wrap plain widgets in [PreferredSize]); it adds to
  /// the app bar's height. Attaches to the default [AppAppBar] and, on its own,
  /// is enough to render one. Ignored when a fully custom [appBar] is supplied —
  /// put the bottom on that app bar instead.
  final PreferredSizeWidget? appBarBottom;

  /// Overrides the neutral semantic page background.
  final Color? backgroundColor;

  /// Explicit optional gradient; takes precedence over [backgroundColor].
  final Gradient? backgroundGradient;

  /// Passthrough to [Scaffold.resizeToAvoidBottomInset]. Leave null for the
  /// Flutter default (`true`). Set `false` on screens with no own text input so
  /// the body doesn't shrink (and risk overflowing) when a keyboard opens for an
  /// overlay above it — e.g. a dialog with a text field shown over this screen.
  final bool? resizeToAvoidBottomInset;

  /// Whether to show the floating scroll-to-top button once the body has
  /// scrolled past a threshold. On by default so every screen (shell tab or
  /// pushed) gets it, sitting clear of the shell's bottom nav; set `false` for
  /// screens whose own vertical gesture shouldn't surface it (e.g. a full-screen
  /// media pager).
  final bool scrollToTop;

  /// Show the shared offline banner under the app bar while the app is
  /// offline (see `AppOfflineBanner`). On by default; set `false` for
  /// screens that present connectivity themselves.
  final bool showOfflineBanner;

  /// Where the default app bar's back button goes when the route has nothing
  /// beneath it (a page opened by a deep link); see [AppAppBar.onBack].
  /// Ignored when a fully custom [appBar] is supplied.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final hasActions = actions != null && actions!.isNotEmpty;
    final effectiveAppBar =
        appBar ??
        ((title != null ||
                titleWidget != null ||
                hasActions ||
                appBarBottom != null)
            ? AppAppBar(
                title: title,
                subtitle: subtitle,
                titleWidget: titleWidget,
                actions: actions,
                bottom: appBarBottom,
                centerTitle: centerTitle,
                onBack: onBack,
              )
            : null);

    // A sticky footer goes in the bottomNavigationBar slot (not
    // Scaffold.bottomSheet): that slot reserves layout space, so the footer
    // never overlaps/blocks the body.
    // Neutral by default; gradients are an explicit project choice.
    final effectiveGradient = backgroundGradient;

    final footer = bottomSheet == null
        ? null
        : SafeArea(
            top: false,
            child: Padding(padding: padding, child: bottomSheet),
          );

    Widget? bottomBar;
    if (bottomNavigationBar != null && footer != null) {
      bottomBar = Column(
        mainAxisSize: MainAxisSize.min,
        children: [footer, bottomNavigationBar!],
      );
    } else {
      bottomBar = footer ?? bottomNavigationBar;
    }

    // Scaffold pins bottomNavigationBar to the physical bottom of the screen —
    // unlike body, it does *not* shift up when the keyboard opens, so the OS
    // keyboard draws over it. Padding it by the keyboard inset pushes it back
    // above the keyboard; MediaQuery reports that inset mid-animation, so this
    // tracks the keyboard's show/hide animation instead of just jumping.
    if (bottomBar != null) {
      bottomBar = Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: bottomBar,
      );
    }

    final padded = Padding(padding: padding, child: body);
    // The banner sits above the page padding, full-bleed under the app bar
    // (or at the top of the safe area when there is no app bar).
    final content = showOfflineBanner
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppOfflineBanner(),
              Flexible(child: padded),
            ],
          )
        : padded;
    // When an app bar is present the Scaffold already offsets the body below the
    // status bar; when there isn't one (e.g. a custom in-body header) SafeArea's
    // top inset does the guarding. On the bottom: a screen with its own footer/
    // nav (bottomBar != null) already reserves that space via the
    // bottomNavigationBar slot, so the body must not double-pad; a screen with
    // neither must safe-pad the bottom itself so content doesn't slide under
    // the shell's transparent bottom nav (MainShell's `extendBody: true` makes
    // that inset available here via MediaQuery).
    final scaffoldBody = safeArea
        ? SafeArea(bottom: bottomBar == null, child: content)
        : content;

    final scaffold = Scaffold(
      // With a gradient the Scaffold must be transparent so the gradient behind
      // it shows through the body; otherwise honour backgroundColor (null keeps
      // the themed default).
      backgroundColor: effectiveGradient != null
          ? Colors.transparent
          : backgroundColor,
      appBar: effectiveAppBar,
      body: scaffoldBody,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomBar,
    );

    final Widget result;
    if (effectiveGradient == null) {
      result = _PushBack(backgroundColor: backgroundColor, child: scaffold);
    } else {
      result = _PushBack(
        backgroundGradient: effectiveGradient,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: effectiveGradient),
          child: scaffold,
        ),
      );
    }

    if (!scrollToTop) return result;
    return _ScrollToTop(child: result);
  }
}

/// Overlays a floating scroll-to-top button on [child] (the whole page). It
/// appears once the body scrolls past [_threshold] and, when tapped, animates
/// the most-recently-scrolled scrollable back to the top.
///
/// Wraps the entire scaffold (outside [_PushBack]) so the button anchors above
/// the shell's transparent bottom nav — the tab's own [MediaQuery] bottom inset
/// includes that nav's height (via `MainShell`'s `extendBody: true`), which is
/// exactly the gap the old shell-level button sat *under*. On a pushed screen
/// there's no nav, so it anchors above the system inset instead.
///
/// It's a [Positioned] child of a [Stack], NOT a [Scaffold.floatingActionButton]
/// — a mounted FAB reserves layout that nudges SnackBars up even while hidden.
class _ScrollToTop extends StatefulWidget {
  const _ScrollToTop({required this.child});

  final Widget child;

  @override
  State<_ScrollToTop> createState() => _ScrollToTopState();
}

class _ScrollToTopState extends State<_ScrollToTop> {
  /// Scroll offset (px) past which the button appears.
  static const double _threshold = 200;

  bool _visible = false;

  /// The most-recently-scrolled position, animated back to the top on tap.
  ScrollPosition? _position;

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    final context = notification.context;
    if (context != null) {
      _position = Scrollable.maybeOf(context)?.position;
    }
    final visible = notification.metrics.pixels > _threshold;
    if (visible != _visible) setState(() => _visible = visible);
    return false;
  }

  Future<void> _scrollToTop() async {
    final position = _position;
    if (position == null || !position.hasContentDimensions) return;
    await position.animateTo(
      0,
      duration: AppDuration.moderate,
      curve: AppCurve.enter,
    );
    if (mounted) setState(() => _visible = false);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: widget.child,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.lg,
          child: IgnorePointer(
            ignoring: !_visible,
            child: Center(
              child: AnimatedScale(
                scale: _visible ? 1 : 0,
                duration: AppMotion.duration(context, AppDuration.normal),
                curve: AppCurve.enter,
                child: AnimatedOpacity(
                  opacity: _visible ? 1 : 0,
                  duration: AppMotion.duration(context, AppDuration.normal),
                  curve: AppCurve.enter,
                  // A raw FloatingActionButton, not AppButton/AppIconButton: the
                  // control is transient page chrome rather than a matched route hero; a
                  // scroll-to-top affordance that floats over scrolling content
                  // and appears/disappears with scroll position.
                  child: FloatingActionButton.small(
                    heroTag: null,
                    tooltip: context.l10n.scrollToTop,
                    onPressed: _scrollToTop,
                    child: const AppIcon(AppIcons.up),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Recedes [child] (scale down + round corners + dim) while an overlay
/// (sheet/dialog/drawer) sits above it, driven by [pushBackControllerProvider].
/// Under reduced motion the effect is skipped entirely, per [AppMotion].
class _PushBack extends ConsumerWidget {
  const _PushBack({
    required this.child,
    this.backgroundColor,
    this.backgroundGradient,
  });

  final Widget child;

  /// The page's own background — painted behind the receding [child] so the
  /// margin it reveals matches the page instead of reading as a gap. Mirrors
  /// [AppScaffold.backgroundColor]/[backgroundGradient]: pass whichever the
  /// scaffold resolved, falling back to the theme's plain background.
  final Color? backgroundColor;
  final Gradient? backgroundGradient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (context.reduceMotion) return child;
    final controller = ref.watch(pushBackControllerProvider);
    final gradient = backgroundGradient;
    final color = backgroundColor ?? context.appColors.background;

    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, child) => SingleMotionBuilder(
        motion: AppMotion.count,
        value: controller.depthTarget,
        from: 0,
        builder: (context, depth, _) {
          final t = math.max(depth, controller.dragExtent);

          // Always the same element tree (backdrop → scale → clip → stack),
          // varying only the numeric params — at t == 0 these are identity
          // (scale 1, radius 0, dim alpha 0), so the tree never changes shape
          // as t crosses 0. An early `if (t <= 0) return child!` here would
          // reparent `child` in and out of this tree on every open/close,
          // deactivating and re-inflating the whole body subtree (and, with
          // it, re-firing autodispose fetches and AppSearchBar's dispose/init
          // pair) — this shape keeps the body's element alive throughout.
          final backdrop = gradient != null
              ? DecoratedBox(decoration: BoxDecoration(gradient: gradient))
              : ColoredBox(color: color);

          return Stack(
            children: [
              Positioned.fill(child: backdrop),
              Transform.scale(
                scale: 1 - ((1 - AppScale.pushedBack) * t),
                alignment: controller.alignment,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.lg * t),
                  child: Stack(
                    children: [
                      child!,
                      IgnorePointer(
                        child: ColoredBox(
                          // token-ok: theme-independent dim over the receding content; alpha follows push-back depth
                          color: Colors.black.withValues(alpha: 0.28 * t),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
