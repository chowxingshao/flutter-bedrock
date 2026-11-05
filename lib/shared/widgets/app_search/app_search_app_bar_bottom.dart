import 'package:flutter_bedrock/shared/theme/resources/app_sizes.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter/widgets.dart';

/// The standard slot for a screen's search bar (plus any inline filter/scope
/// row that belongs *with* it) in [AppScaffold.appBarBottom], so every
/// screen's search sits pinned below the app-bar title instead of scrolling
/// away with the body, and the body itself reverts to the scaffold's own
/// page padding.
///
/// [child] is usually an [AppSearchBar] — pass it
/// `constraints: const BoxConstraints(minWidth: 0)` since the app bar's
/// bottom slot is narrower than Material's default `SearchBar` `minWidth`
/// (360). For a search bar paired with a filter-chips row (or similar),
/// pass a `Column` as [child] and set [extraHeight] to that row's own
/// height so [preferredSize] still budgets for it correctly.
///
/// ```dart
/// AppScaffold(
///   appBarBottom: AppSearchAppBarBottom(
///     child: AppSearchBar(
///       hintText: l10n.usersSearchHint,
///       onChanged: controller.setSearch,
///       constraints: const BoxConstraints(minWidth: 0),
///     ),
///   ),
///   body: ...,
/// )
/// ```
class AppSearchAppBarBottom extends StatelessWidget
    implements PreferredSizeWidget {
  const AppSearchAppBarBottom({
    required this.child,
    this.extraHeight = 0,
    super.key,
  });

  final Widget child;

  /// Height of anything in [child] beyond the search field itself (e.g. a
  /// filter-chips row stacked below it), so [preferredSize] stays accurate.
  final double extraHeight;

  /// The search field's own themed height (`AppSearchTheme.searchBar`'s
  /// `minHeight`), plus this slot's top/bottom padding.
  static const double _fieldHeight = AppSizes.controlHeight;
  static const double _verticalPadding = AppSpacing.sm;

  @override
  Size get preferredSize => Size.fromHeight(
    _fieldHeight + (_verticalPadding * 2) + extraHeight,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        _verticalPadding,
        AppSpacing.lg,
        _verticalPadding,
      ),
      child: child,
    );
  }
}
