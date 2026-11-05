import 'package:flutter_bedrock/shared/utils/app_haptics.dart';
import 'package:flutter/material.dart';

/// Fills at least the viewport height and vertically **centres** its [child],
/// and — when [onRefresh] is given — makes it pull-to-refreshable. The standard
/// wrapper for a centred empty / placeholder state (e.g. an [AppEmptyState]) that
/// must still overscroll to trigger a refresh.
///
/// Used by `AppAsyncView`'s empty state and by the few custom empty widgets that
/// don't go through it, so "empty" looks identical everywhere.
class AppRefreshableCenter extends StatelessWidget {
  const AppRefreshableCenter({required this.child, this.onRefresh, super.key});

  final Widget child;

  /// Pull-to-refresh handler; when null the content is centred but not
  /// refreshable.
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final view = LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: child,
        ),
      ),
    );
    final refresh = onRefresh;
    return refresh == null
        ? view
        : RefreshIndicator(
            onRefresh: () {
              AppHaptics.selection();
              return refresh();
            },
            child: view,
          );
  }
}
