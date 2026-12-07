import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';

/// Replaces Flutter's grey error box in release builds.
///
/// [verbose] (pass `kDebugMode`) keeps Flutter's detailed red screen, which
/// is the quickest way to find the bug. Otherwise every build error renders
/// [AppBuildErrorView]; the error itself is already logged, redacted, by
/// `FlutterError.onError` in `bootstrap.dart`.
void installErrorWidgetBuilder({required bool verbose}) {
  if (verbose) return;
  ErrorWidget.builder = (_) => const AppBuildErrorView();
}

/// A calm fallback for a subtree that threw while building.
///
/// It may replace anything from one list row to the whole app, so it never
/// assumes its ancestors:
/// * with the app theme and localizations available it shows [AppErrorView];
/// * without them it shows an English message using the constant
///   [AppColors.light] palette, adding its own [Directionality];
/// * in a slot smaller than [compactWidth] × [compactHeight] it shows only
///   the error icon (with a semantics label) so it cannot overflow.
///
/// No exception text or stack trace is ever shown.
class AppBuildErrorView extends StatelessWidget {
  const AppBuildErrorView({super.key});

  static const double compactHeight = 120;
  static const double compactWidth = 200;
  static const String fallbackTitle = 'Something went wrong';
  static const String fallbackMessage =
      "This part of the screen couldn't be shown.";

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(
      context,
      AppLocalizations,
    );
    final themed =
        Localizations.maybeLocaleOf(context) != null && _hasAppTheme(context);
    final title = l10n?.errorTitle ?? fallbackTitle;
    final message = l10n?.errorBuildMessage ?? fallbackMessage;

    final view = LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxHeight < compactHeight ||
            constraints.maxWidth < compactWidth;
        if (compact) {
          return Center(
            child: AppIcon(
              AppIcons.error,
              color: themed
                  ? Theme.of(context).extension<AppColors>()!.error
                  : AppColors.light.error,
              semanticLabel: title,
            ),
          );
        }
        // Scrolls when the slot is shorter than the content (large text).
        return _scrollable(
          constraints,
          l10n != null && themed
              ? AppErrorView(title: title, message: message)
              : _fallbackContent(title, message),
        );
      },
    );

    if (Directionality.maybeOf(context) != null) return view;
    return Directionality(textDirection: TextDirection.ltr, child: view);
  }

  static Widget _scrollable(BoxConstraints constraints, Widget child) =>
      // An unbounded slot (list row, Column child) shrink-wraps as before.
      !constraints.hasBoundedHeight
      ? child
      : SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: child,
          ),
        );

  static Widget _fallbackContent(String title, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(AppIcons.error, color: AppColors.light.error),
            const SizedBox(height: AppSpacing.sm),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.light.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.light.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  static bool _hasAppTheme(BuildContext context) {
    final theme = context.findAncestorWidgetOfExactType<Theme>();
    return theme?.data.extension<AppColors>() != null;
  }
}
