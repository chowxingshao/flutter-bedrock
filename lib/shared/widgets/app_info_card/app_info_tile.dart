import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';

/// One row inside an [AppInfoCard] (Figma "Info Card" row): an icon + a
/// value/field-name pair, e.g. `Annual Leave` over `Leave type`.
///
/// **Emphasis is inverted** versus a normal [ListTile]: [title] is the row's
/// *value* (styled as the primary line) and [subtitle] is the *field name*
/// (styled secondary, underneath) — the opposite of a typical title/subtitle
/// pairing. A thin wrapper over stock [ListTile], styled entirely by
/// [ListTileTheme] (`AppListTileTheme.listTile`) — no `style:` is set here.
///
/// [contentPadding] and [minTileHeight] are set **per-instance**, not in
/// [ListTileTheme] — both are global knobs. Setting them centrally would also
/// collapse other `ListTile`-based surfaces (e.g. an action sheet or a
/// picker list) and `AppBanner`, all of which rely on `ListTile`'s default
/// padding and 48px tap target.
class AppInfoTile extends StatelessWidget {
  const AppInfoTile({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.maxLines = 2,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final tile = ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 0,
      leading: leading,
      title: Text(title, maxLines: maxLines, overflow: TextOverflow.ellipsis),
      subtitle: subtitle == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                subtitle!,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
              ),
            ),
      trailing: trailing,
      onTap: onTap,
      enabled: enabled,
    );

    if (onTap == null) return tile;
    // Compact mode drops below the 48px accessibility tap target — restore it
    // for tappable rows only, since read-only rows have no target to protect.
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.controlHeight),
      child: tile,
    );
  }
}
