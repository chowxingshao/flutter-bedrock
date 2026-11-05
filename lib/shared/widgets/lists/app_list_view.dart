import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';

/// A thin wrapper over Material's [ListView] whose only job is to make
/// **zero padding the default** — the app's screens sit inside [AppScaffold],
/// which already supplies the outer padding, so lists almost always want
/// `EdgeInsets.zero` and repeating it at every call site was noise.
///
/// Pass [padding] to override (e.g. a horizontal inset for a scroll-edge
/// bleed, or a bottom inset to clear the nav bar). The three constructors
/// mirror the [ListView] ones you actually use:
///
/// ```dart
/// AppListView(children: [...])                       // ListView(...)
/// AppListView.builder(itemCount: n, itemBuilder: ..) // ListView.builder(...)
/// AppListView.separated(                             // ListView.separated(...)
///   itemCount: n, itemBuilder: ..)                    // gap defaults to
///                                                      // defaultSeparatorBuilder
/// ```
class AppListView extends StatelessWidget {
  /// A list from an explicit [children] list (like `ListView(children: ...)`).
  const AppListView({
    required List<Widget> this.children,
    this.padding = EdgeInsets.zero,
    this.scrollDirection = Axis.vertical,
    this.physics,
    this.controller,
    this.shrinkWrap = false,
    this.primary,
    super.key,
  }) : itemCount = null,
       itemBuilder = null,
       separatorBuilder = null;

  /// A lazily-built list (like `ListView.builder`).
  const AppListView.builder({
    required int this.itemCount,
    required IndexedWidgetBuilder this.itemBuilder,
    this.padding = EdgeInsets.zero,
    this.scrollDirection = Axis.vertical,
    this.physics,
    this.controller,
    this.shrinkWrap = false,
    this.primary,
    super.key,
  }) : children = null,
       separatorBuilder = null;

  /// A lazily-built list with separators (like `ListView.separated`).
  ///
  /// [separatorBuilder] defaults to [defaultSeparatorBuilder] (an
  /// [AppSpacing.lg] gap) — pass it only to override, e.g. a [Divider] or a
  /// horizontal gap.
  const AppListView.separated({
    required int this.itemCount,
    required IndexedWidgetBuilder this.itemBuilder,
    IndexedWidgetBuilder this.separatorBuilder = defaultSeparatorBuilder,
    this.padding = EdgeInsets.zero,
    this.scrollDirection = Axis.vertical,
    this.physics,
    this.controller,
    this.shrinkWrap = false,
    this.primary,
    super.key,
  }) : children = null;

  /// The default gap between items for [AppListView.separated] and anything
  /// built on it — a single source of truth so call sites don't each repeat
  /// their own `SizedBox`.
  static Widget defaultSeparatorBuilder(BuildContext context, int index) =>
      const SizedBox(height: AppSpacing.md);

  final List<Widget>? children;
  final int? itemCount;
  final IndexedWidgetBuilder? itemBuilder;
  final IndexedWidgetBuilder? separatorBuilder;
  final EdgeInsetsGeometry padding;
  final Axis scrollDirection;
  final ScrollPhysics? physics;
  final ScrollController? controller;
  final bool shrinkWrap;
  final bool? primary;

  @override
  Widget build(BuildContext context) {
    // Read into locals so the null checks promote (fields don't `!`-away).
    final itemBuilder = this.itemBuilder;
    final separatorBuilder = this.separatorBuilder;

    // `NeverScrollableScrollPhysics` only disables the drag gesture — it
    // doesn't bound the list's own layout. A list declaring "I'm embedded
    // inside another scrollable" this way needs shrinkWrap too, or it fails
    // to lay out when its parent gives it unbounded height (e.g. sitting
    // inside a SingleChildScrollView). Deriving it here means every call
    // site gets this for free instead of repeating both flags.
    final effectiveShrinkWrap =
        shrinkWrap || physics is NeverScrollableScrollPhysics;

    if (itemBuilder != null && separatorBuilder != null) {
      return ListView.separated(
        padding: padding,
        scrollDirection: scrollDirection,
        physics: physics,
        controller: controller,
        shrinkWrap: effectiveShrinkWrap,
        primary: primary,
        itemCount: itemCount ?? 0,
        itemBuilder: itemBuilder,
        separatorBuilder: separatorBuilder,
      );
    }
    if (itemBuilder != null) {
      return ListView.builder(
        padding: padding,
        scrollDirection: scrollDirection,
        physics: physics,
        controller: controller,
        shrinkWrap: effectiveShrinkWrap,
        primary: primary,
        itemCount: itemCount ?? 0,
        itemBuilder: itemBuilder,
      );
    }
    return ListView(
      padding: padding,
      scrollDirection: scrollDirection,
      physics: physics,
      controller: controller,
      shrinkWrap: effectiveShrinkWrap,
      primary: primary,
      children: children ?? const [],
    );
  }
}
