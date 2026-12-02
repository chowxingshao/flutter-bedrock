import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_radius.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_sizes.dart';
import 'package:flutter_bedrock/shared/widgets/app_badge/app_badge.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';

/// A debounced search field — a thin wrapper over Material's [SearchBar],
/// styled centrally via `AppSearchTheme` / `SearchBarThemeData` (so it inherits
/// the app's surface, radius and text styles; don't restyle it here).
///
/// Fires [onChanged] with the **trimmed** term after the user pauses typing for
/// [debounce], so list controllers issue one request per pause instead of one
/// per keystroke. A leading magnifier and a trailing clear button (shown once
/// there is text) are built in; clearing empties the field and fires
/// `onChanged('')` immediately. Pass [onFilterPressed] to add a filter icon
/// after the clear button — the chip row for the filters it opens is a
/// sibling row of shared `AppFilterChip` controls, placed directly below.
///
/// On mount it also fires [onChanged] once with its (usually empty) initial
/// term. List feed controllers often outlive the screen — e.g. the announcements
/// feed is kept alive by the dashboard — so a search left un-cleared would
/// survive a back-navigation while a fresh, empty bar re-mounts, leaving the
/// list filtered with no visible term. Syncing the owner to the empty field on
/// mount resets that stale search (a no-op when already in sync).
class AppSearchBar extends StatefulWidget {
  const AppSearchBar({
    required this.hintText,
    required this.onChanged,
    this.initialValue,
    this.debounce = const Duration(milliseconds: 300),
    this.clearOnDispose = false,
    this.autofocus = false,
    this.constraints,
    this.onFilterPressed,
    this.hasActiveFilters = false,
    this.shape = AppShape.pill,
    super.key,
  });

  /// Placeholder shown when the field is empty (e.g. "Search announcements").
  final String hintText;

  /// Called with the trimmed term after the user stops typing for [debounce],
  /// and immediately (with `''`) when the field is cleared.
  final ValueChanged<String> onChanged;

  /// Seeds the field (e.g. restoring a previously entered term).
  final String? initialValue;

  /// How long to wait after the last keystroke before firing [onChanged].
  final Duration debounce;

  /// When true, fires `onChanged('')` as the bar is disposed. Enable this when
  /// the feed controller behind [onChanged] is **kept alive by another screen**
  /// — e.g. the Events / Announcements feeds are previewed on the always-alive
  /// dashboard, so a search left here would keep those previews filtered after
  /// you navigate back. Leave it off for screens whose controller auto-disposes
  /// on leave (its search is discarded anyway).
  final bool clearOnDispose;

  /// Focuses the field (and raises the keyboard) as soon as it mounts — for a
  /// search opened on demand, e.g. the in-chat search in the app bar.
  final bool autofocus;

  /// Overrides Material's default [SearchBar] size constraints. Material
  /// defaults to `minWidth: 360`, which overflows a narrow slot like an app-bar
  /// title; pass a looser constraint there (e.g. `minWidth: 0`).
  final BoxConstraints? constraints;

  /// Shows a filter [IconButton] inside the bar, after the clear button —
  /// opens a filter sheet, so the control lives in the search field instead
  /// of beside it. `null` (default) omits it entirely.
  final VoidCallback? onFilterPressed;

  /// Shows a status dot on the filter icon when true — the single source of
  /// truth is the owning feature's filter state.
  /// Ignored when [onFilterPressed] is null.
  final bool hasActiveFilters;

  /// Rounded (default) or fully-pill corners.
  final AppShape shape;

  @override
  State<AppSearchBar> createState() => _AppSearchBarState();
}

class _AppSearchBarState extends State<AppSearchBar> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    // Sync the owner to this bar's initial term once the first frame is up
    // (mutating the feed provider mid-build isn't allowed). Clears a stale
    // search held by a long-lived controller when the screen is re-entered.
    final initial = widget.initialValue?.trim() ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onChanged(initial);
    });
  }

  /// Follows a new [AppSearchBar.initialValue] — a deep link or Back to a
  /// different `?q=` — unless the user has a keystroke waiting to be sent,
  /// so the owner's echo of a half-typed term never overwrites the field.
  @override
  void didUpdateWidget(AppSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.initialValue ?? '';
    final pending = _debounce?.isActive ?? false;
    if (next != (oldWidget.initialValue ?? '') &&
        !pending &&
        next != _controller.text.trim()) {
      _controller.text = next;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    if (widget.clearOnDispose) {
      // Reset the (kept-alive) feed controller as we leave, so screens sharing
      // it (dashboard previews) show the full list again. Deferred past the
      // pop's build/finalize so we don't mutate the provider mid-build.
      final onChanged = widget.onChanged;
      scheduleMicrotask(() => onChanged(''));
    }
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(widget.debounce, () => widget.onChanged(value.trim()));
    // Rebuild so the clear button appears/disappears with the text.
    setState(() {});
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    widget.onChanged('');
    setState(() {});
  }

  /// [widget.constraints] with an unset (`0`) `minHeight` floored to the
  /// themed control height. Callers override [constraints] only to loosen
  /// Material's 360 `minWidth` (see the field doc), leaving `minHeight` at
  /// `BoxConstraints`'s `0` default — with no trailing icon to force a taller
  /// intrinsic row (e.g. no [onFilterPressed]), that collapses the bar to its
  /// text-line height instead of the control height every other screen gets.
  BoxConstraints? get _effectiveConstraints {
    final constraints = widget.constraints;
    if (constraints == null || constraints.minHeight != 0) return constraints;
    return constraints.copyWith(minHeight: AppSizes.controlHeight);
  }

  @override
  Widget build(BuildContext context) {
    return SearchBar(
      controller: _controller,
      hintText: widget.hintText,
      onChanged: _onChanged,
      autoFocus: widget.autofocus,
      constraints: _effectiveConstraints,
      // Per-instance corner shape; the rest of the chrome stays in SearchBarThemeData.
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            widget.shape == AppShape.pill ? AppRadius.pill : AppRadius.md,
          ),
        ),
      ),
      leading: const AppIcon(AppIcons.search),
      // Every entry below is a raw IconButton, not AppIconButton:
      // SearchBar.trailing sizes and lays these out itself, and
      // AppIconButton's fixed 32/40/48 box wouldn't fit its slot.
      trailing: [
        if (widget.onFilterPressed != null)
          // Reserved even when empty (rather than appear/disappear with the
          // text) so the filter icon after it doesn't slide left the moment
          // the user starts typing.
          Visibility(
            visible: _controller.text.isNotEmpty,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: IconButton(
              icon: const AppIcon(AppIcons.close),
              tooltip: context.l10n.actionClear,
              onPressed: _clear,
            ),
          )
        else if (_controller.text.isNotEmpty)
          IconButton(
            icon: const AppIcon(AppIcons.close),
            tooltip: context.l10n.actionClear,
            onPressed: _clear,
          ),
        if (widget.onFilterPressed != null)
          IconButton(
            icon: AppIcon(
              AppIcons.filter,
              badge: AppBadge(show: widget.hasActiveFilters),
            ),
            tooltip: context.l10n.filtersTooltip,
            onPressed: widget.onFilterPressed,
          ),
      ],
    );
  }
}
