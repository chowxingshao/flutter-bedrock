import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_content_transition.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/skeleton.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_refreshable_center.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Renders an [AsyncValue] with consistent loading / error / (optional) empty /
/// data states, so screens stop re-implementing `value.when(...)`.
///
/// ```dart
/// AppAsyncView<List<Leave>>(
///   value: ref.watch(leaveControllerProvider),
///   onRetry: () => ref.read(leaveControllerProvider.notifier).refresh(),
///   isEmpty: (items) => items.isEmpty,
///   emptyBuilder: (context) => const AppEmptyState(title: 'No leave yet'),
///   data: (items) => LeaveList(items),
/// )
/// ```
class AppAsyncView<T> extends StatelessWidget {
  const AppAsyncView({
    required this.value,
    required this.data,
    this.onRetry,
    this.onRefresh,
    this.isEmpty,
    this.emptyBuilder,
    this.loadingBuilder,
    super.key,
  });

  final AsyncValue<T> value;

  /// Builds the UI for resolved data.
  final Widget Function(T data) data;

  /// Retry callback shown on the error state.
  final VoidCallback? onRetry;

  /// Pull-to-refresh for the **empty** state. When set, the empty state becomes
  /// pull-to-refreshable (so an empty list can still be refreshed). The data
  /// state manages its own refresh (its list wraps its own [RefreshIndicator]).
  final Future<void> Function()? onRefresh;

  /// Returns `true` when [data] should be treated as empty. Requires
  /// [emptyBuilder] to take effect.
  final bool Function(T data)? isEmpty;

  /// Builds the empty-state content — return a plain [AppEmptyState]; the view
  /// centres it in the viewport and (with [onRefresh]) makes it refreshable, so
  /// callers no longer hand-roll a `RefreshIndicator` + spacer.
  final WidgetBuilder? emptyBuilder;

  /// Custom loading widget; defaults to a shimmering skeleton list
  /// ([AppListSkeleton]). Previous data is kept visible during refreshes (only
  /// the first load shows this).
  final WidgetBuilder? loadingBuilder;

  @override
  Widget build(BuildContext context) {
    // Each state carries a stable key so [AppContentTransition] below can tell
    // when the view actually changes state (and only then fades through — data
    // refreshes keep the same key and update in place). Each state's content is
    // also wrapped in a [RepaintBoundary]: when a branch first mounts (e.g. a
    // bottom-nav tab visited for the first time) the load can resolve within the
    // same frame, so the transition's internal Stack mutation (swapping the
    // skeleton for real content) races the ancestor IndexedStack's own branch
    // insertion — without the boundary that can trip a framework semantics
    // assertion (`!semantics.parentDataDirty`) during that frame.
    final current = value.when(
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      loading: () => KeyedSubtree(
        key: const ValueKey('async-loading'),
        child: RepaintBoundary(
          child: loadingBuilder?.call(context) ?? const AppListSkeleton(),
        ),
      ),
      error: (error, _) => KeyedSubtree(
        key: const ValueKey('async-error'),
        child: RepaintBoundary(
          child: AppErrorView(
            exception: error is AppException ? error : null,
            message: error is AppException ? null : context.l10n.errorGeneric,
            onRetry: onRetry,
            retryLabel: context.l10n.actionRetry,
          ),
        ),
      ),
      data: (resolved) {
        final showEmpty =
            (isEmpty?.call(resolved) ?? false) && emptyBuilder != null;
        return KeyedSubtree(
          key: ValueKey(showEmpty ? 'async-empty' : 'async-data'),
          child: RepaintBoundary(
            child: showEmpty ? _empty(context) : data(resolved),
          ),
        );
      },
    );

    // Fade-through between states so the skeleton eases out as the resolved UI
    // eases in, instead of snapping. The first frame has no outgoing child, so
    // the skeleton still appears immediately.
    return AppContentTransition(child: current);
  }

  /// The empty state, centred in (at least) the full viewport so it reads the
  /// same on every screen, and — when [onRefresh] is set — wrapped in a
  /// pull-to-refresh so an empty list can still be refreshed. The scroll view
  /// makes it overscrollable (needed for the refresh gesture) while the
  /// [ConstrainedBox] keeps the content vertically centred.
  Widget _empty(BuildContext context) =>
      AppRefreshableCenter(onRefresh: onRefresh, child: emptyBuilder!(context));
}
