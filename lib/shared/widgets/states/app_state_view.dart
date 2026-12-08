import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';

/// The shared centred layout behind [AppEmptyState] and [AppErrorView]
/// (Figma page `127:2`): an optional [graphic], a bold [title], an optional
/// secondary [message], then an optional [action] — each separated by a
/// uniform gap. Internal — the two public widgets compose it; nothing else
/// should reach for it directly.
///
/// A layout-only group (no shared Flutter `*ThemeData`), unlike the other
/// `shared/widgets/<group>/` folders which share one theme builder at the
/// parent — a deliberate extension of the group pattern.
///
/// Its [LayoutBuilder] means it cannot be measured intrinsically: do not put
/// it in an `IntrinsicHeight` or an intrinsic-sized dialog.
class AppStateView extends StatelessWidget {
  const AppStateView({
    required this.title,
    this.message,
    this.graphic,
    this.action,
    super.key,
  });

  final String title;
  final String? message;
  final Widget? graphic;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = context.appText;

    final content = Center(
      child: Padding(
        // Figma spec: 32px padding.
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (graphic != null) ...[
              graphic!,
              const SizedBox(height: AppSpacing.md),
            ],
            Text(title, style: text.titleLarge, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: text.bodyMedium.copyWith(color: colors.textSecondary),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpacing.md),
              action!,
            ],
          ],
        ),
      ),
    );
    return LayoutBuilder(
      // Scrolls when the slot is shorter than the content (large text, a
      // landscape phone); an unbounded slot (list row) shrink-wraps as before.
      builder: (context, constraints) => !constraints.hasBoundedHeight
          ? content
          : SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: content,
              ),
            ),
    );
  }
}
