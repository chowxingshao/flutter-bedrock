import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter/material.dart';

/// An [AppCard] holding a list of [children] (typically [AppInfoTile]s)
/// separated by hairline dividers, with an optional [label] heading above.
///
/// Generalised from the Profile screen's settings groups — the same "card of
/// divided rows" shape, without a settings-specific name, so info rows
/// (Leave/Ticket detail) and settings rows (Profile) share one widget.
class AppInfoCard extends StatelessWidget {
  const AppInfoCard({
    required this.children,
    this.variant = AppCardVariant.outlined,
    this.divided = true,
    this.label,
    super.key,
  });

  /// Optional muted heading above the card (e.g. "Account", "Preferences").
  final String? label;

  /// The card's rows, separated by a divider when [divided] is true.
  final List<Widget> children;

  final AppCardVariant variant;

  /// Whether a hairline [Divider] separates each pair of [children].
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final text = context.appText;
    final colors = context.appColors;

    // Inner padding is [AppCard]'s own default — not overridden here, so the
    // card always follows whatever `theme_data/` sets centrally.
    final card = AppCard(
      variant: variant,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            // `Divider`'s themed `space` (AppSpacing.md) would blow out the
            // Info Card's tight row rhythm — pin `height` to override it.
            if (i > 0 && divided) const Divider(height: AppBorderWidth.thin),
            children[i],
          ],
        ],
      ),
    );

    if (label == null) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            label!,
            style: text.labelSmall.copyWith(color: colors.textSecondary),
          ),
        ),
        card,
      ],
    );
  }
}
