import 'package:flutter_bedrock/core/navigation/push_back_controller.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Standard content padding inside a sheet built by [showAppBottomSheet].
const EdgeInsets _kSheetPadding = EdgeInsets.fromLTRB(
  AppSpacing.lg,
  AppSpacing.sm,
  AppSpacing.lg,
  AppSpacing.lg,
);

/// The app's one entry point for a bottom sheet (Figma `BottomSheet`):
/// `isScrollControlled`, `useRootNavigator`, `useSafeArea`, the drag handle
/// (from `AppBottomSheetTheme`), an optional [title], and standard content
/// padding, all handled centrally instead of re-typed at every call site.
///
/// Two shapes, picked by [expandable]:
/// * **`false`** (default) — a content-sized sheet that grows with [builder]'s
///   child; the keyboard lifts it so a focused [AppTextField] never gets
///   covered. Use for short sheets: pickers, short filters, an offsite reason.
/// * **`true`** — a [DraggableScrollableSheet] the user can drag up to
///   [maxSize] and down to dismiss; [builder]'s scrollable content binds to
///   the given `ScrollController` so dragging and scrolling stay continuous.
///   Use for long/list sheets: a team board, comments, an invitee picker, a
///   note viewer, a filter with a long body.
///
/// ```dart
/// showAppBottomSheet<void>(
///   context,
///   title: l10n.teamBoardTitle,
///   expandable: true,
///   builder: (context, scrollController) => TeamBoardSheetBody(
///     controller: scrollController,
///   ),
/// );
/// ```
Future<T?> showAppBottomSheet<T>(
  BuildContext context, {
  required Widget Function(
    BuildContext context,
    ScrollController scrollController,
  )
  builder,
  String? title,
  bool expandable = false,
  double initialSize = 0.6,
  double minSize = 0.4,
  double maxSize = 0.95,
  bool isDismissible = true,
}) {
  Widget titleText(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Text(title!, style: context.appText.titleLarge),
  );

  // Captured up front — the sheet route can outlive whatever widget called
  // this (a menu item, a button in a screen that pops itself), so reading
  // the container off `context` again at completion time isn't safe.
  final pushBack = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(pushBackControllerProvider);

  final future = showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    builder: (sheetContext) {
      if (expandable) {
        return NotificationListener<DraggableScrollableNotification>(
          onNotification: (notification) {
            pushBack.updateDragExtent(
              notification.extent,
              minExtent: notification.minExtent,
              maxExtent: notification.maxExtent,
            );
            return false;
          },
          child: DraggableScrollableSheet(
            expand: false,
            snap: true,
            initialChildSize: initialSize,
            minChildSize: minSize,
            maxChildSize: maxSize,
            builder: (context, scrollController) => Padding(
              padding: _kSheetPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title != null) titleText(context),
                  Expanded(child: builder(context, scrollController)),
                ],
              ),
            ),
          ),
        );
      }

      final scrollController = ScrollController();
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SingleChildScrollView(
          controller: scrollController,
          padding: _kSheetPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null) titleText(sheetContext),
              builder(sheetContext, scrollController),
            ],
          ),
        ),
      );
    },
  );
  // The route's own pop already un-recedes the background (via
  // PushBackRouteObserver); this only clears a live drag extent so a sheet
  // dismissed mid-drag doesn't leave the background permanently pushed back.
  return future.whenComplete(pushBack.resetDrag);
}
