import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_text_hero.dart';

/// The shared Material list row. Product-specific row layouts belong in features.
class AppListTile extends StatelessWidget {
  const AppListTile({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
    this.selected = false,
    this.contentPadding,
    this.titleHeroTag,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enabled;
  final bool selected;
  final EdgeInsetsGeometry? contentPadding;

  /// When set, the title is an [AppTextHero] with this tag, so it can fly to
  /// a matching heading on the next route.
  final Object? titleHeroTag;

  @override
  Widget build(BuildContext context) => ListTile(
    title: titleHeroTag == null
        ? Text(title)
        : AppTextHero(tag: titleHeroTag!, text: title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    leading: leading,
    trailing: trailing,
    onTap: onTap,
    onLongPress: onLongPress,
    enabled: enabled,
    selected: selected,
    contentPadding: contentPadding,
  );
}
