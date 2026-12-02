import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:go_router/go_router.dart';

/// Leaving a page that may have been opened by a deep link.
extension AppNavigation on BuildContext {
  /// Pops with [result] when there is a page beneath; otherwise goes Home.
  ///
  /// A deep link replaces the whole stack, so a linked page (`/items/1`,
  /// `/items/1/edit`) can be the only one and `pop()` would throw
  /// (docs/deep-links.md). Use this to leave after a save or a delete.
  void popOrGoHome<T extends Object?>([T? result]) {
    if (canPop()) {
      pop(result);
    } else {
      go(Routes.home);
    }
  }
}
