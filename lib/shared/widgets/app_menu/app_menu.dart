import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';

// Re-export the tone so callers get it from the menu (the public entry).
export 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';

/// One row in an [AppMenu]. Figma shows two states: a neutral **default**
/// (leave [tone] null — inherits the ambient menu colours) and a red
/// **destructive** action (`tone: AppTone.error`), e.g. "Delete".
class AppMenuItem {
  const AppMenuItem({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tone,
    this.foregroundColor,
  });

  final AppIconData icon;
  final String label;
  final VoidCallback? onPressed;

  /// Null renders with the ambient neutral colour (`AppMenuTheme.menuButton`).
  final AppTone? tone;

  /// Per-instance override; defaults to the colour resolved from [tone].
  final Color? foregroundColor;
}

/// A dropdown menu (Figma `AppMenu`) anchored to a trigger widget you build
/// yourself. A thin wrapper over Material's [MenuAnchor] + [MenuItemButton] —
/// already themed by `AppMenuTheme` (surface/shape) and `MenuButtonThemeData`
/// (row style) — this only types [items] and applies each [AppMenuItem]'s tone.
///
/// ```dart
/// AppMenu(
///   items: [
///     AppMenuItem(icon: AppIcons.edit, label: 'Edit', onPressed: _edit),
///     AppMenuItem(icon: AppIcons.delete, label: 'Delete', tone: AppTone.error, onPressed: _delete),
///   ],
///   builder: (context, toggle) => AppIconButton(icon: AppIcons.moreOptions, onPressed: toggle),
/// )
/// ```
class AppMenu extends StatelessWidget {
  const AppMenu({
    required this.items,
    required this.builder,
    this.alignmentOffset = const Offset(-AppSpacing.md, AppSpacing.xs),
    super.key,
  });

  final List<AppMenuItem> items;

  /// Builds the trigger widget; call `toggle()` (e.g. from an [IconButton]'s
  /// `onPressed`) to open the menu, or close it if a second tap finds it
  /// already open.
  final Widget Function(BuildContext context, VoidCallback toggle) builder;

  /// Nudges the menu from its default anchor position. Defaults to a
  /// comfortable inset from the trigger's edge (and down off it) so the menu
  /// never touches the screen edge; override per-instance if a trigger needs
  /// a different offset.
  final Offset? alignmentOffset;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      alignmentOffset: alignmentOffset,
      // Without this, the tap that dismisses the menu (outside tap) also
      // reaches the trigger underneath, which calls open() again — the menu
      // flickers closed then immediately reopens. Consuming the tap makes a
      // second press on the trigger simply close the menu.
      consumeOutsideTap: true,
      menuChildren: [
        for (final item in items) _AppMenuItemButton(item: item),
      ],
      builder: (context, controller, _) => builder(
        context,
        () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

class _AppMenuItemButton extends StatelessWidget {
  const _AppMenuItemButton({required this.item});

  final AppMenuItem item;

  @override
  Widget build(BuildContext context) {
    final color =
        item.foregroundColor ?? item.tone?.resolve(context.appColors).color;

    return MenuItemButton(
      onPressed: item.onPressed,
      style: color != null
          ? MenuItemButton.styleFrom(foregroundColor: color)
          : null,
      leadingIcon: AppIcon(item.icon, size: AppIconSize.sm, color: color),
      child: Text(item.label),
    );
  }
}
