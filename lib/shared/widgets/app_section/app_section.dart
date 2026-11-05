import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';

/// A `titleSmall` heading over free-form body [child], with an optional
/// trailing [action] beside the heading. Spacing *between* sections is the
/// call site's responsibility — this only lays out one section.
class AppSection extends StatelessWidget {
  const AppSection({
    required this.title,
    required this.child,
    this.action,
    super.key,
  });

  /// Convenience for a body that's just prose, styled `bodyLarge` +
  /// `textSecondary` so callers don't re-derive it.
  factory AppSection.text({
    required String title,
    required String body,
    Widget? action,
    Key? key,
  }) => AppSection(
    key: key,
    title: title,
    action: action,
    child: Builder(
      builder: (context) => Text(
        body,
        style: context.appText.bodyLarge.copyWith(
          color: context.appColors.textSecondary,
        ),
      ),
    ),
  );

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = context.appText;
    final heading = Text(title, style: text.titleSmall);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (action == null)
          heading
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [heading, action!],
          ),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}
