import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter/material.dart';

/// A small `labelSmall` group label stacked above [child] (Figma `Frame`:
/// e.g. "New" / "Earlier" above a notification, a date above an attendance
/// day's card).
///
/// Distinct from [AppSection] (a `titleSmall` heading with an optional
/// trailing action, used to group a detail screen's own content): this is
/// the lighter-weight label for grouping *rows within a list*, so the
/// grouping logic (which rows get a label) stays with the caller.
class AppSectionLabel extends StatelessWidget {
  const AppSectionLabel({
    required this.label,
    required this.child,
    super.key,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.sm,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            label,
            style: context.appText.labelSmall.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ),
        child,
      ],
    );
  }
}
