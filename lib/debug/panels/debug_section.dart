import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';

/// A titled card of rows in a debug panel.
class DebugSection extends StatelessWidget {
  const DebugSection({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: context.appText.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          ...children,
        ],
      ),
    ),
  );
}

/// A label and its value.
class DebugValueRow extends StatelessWidget {
  const DebugValueRow(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => AppListTile(
    title: label,
    subtitle: value,
    contentPadding: EdgeInsets.zero,
  );
}
