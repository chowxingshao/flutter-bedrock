import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/utils/app_haptics.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';

/// A compact on/off switch that can show an icon inside the thumb —
/// [activeIcon] when on, [inactiveIcon] when off.
///
/// Wraps Material's [Switch]. Because `Switch.thumbIcon` only accepts Material
/// `Icon`s, the thumb icons are the one sanctioned exception to the app's
/// HugeIcons-only rule (see `tool/check_material_icons.dart` — pass them with an
/// `// ignore: material_icons` comment at the call site). All other icons must
/// still go through [AppIcon].
///
/// Pass a `null` [onChanged] to render the switch disabled (dimmed, not
/// tappable).
class AppSwitch extends StatelessWidget {
  const AppSwitch({
    required this.value,
    required this.onChanged,
    this.label,
    this.activeIcon,
    this.inactiveIcon,
    super.key,
  });

  final String? label;
  final bool value;

  /// Called with the new value on tap. `null` disables the switch.
  final ValueChanged<bool>? onChanged;

  /// Optional icon shown inside the thumb when the switch is ON.
  final Icon? activeIcon;

  /// Optional icon shown inside the thumb when the switch is OFF.
  final Icon? inactiveIcon;

  @override
  Widget build(BuildContext context) {
    final hasIcons = activeIcon != null || inactiveIcon != null;

    final control = Switch(
      value: value,
      onChanged: onChanged == null
          ? null
          : (next) {
              AppHaptics.selection();
              onChanged!(next);
            },
      thumbIcon: hasIcons
          ? WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) return activeIcon;
              return inactiveIcon;
            })
          : null,
    );
    return label == null
        ? control
        : MergeSemantics(
            child: Row(
              children: [
                Expanded(child: Text(label!)),
                control,
              ],
            ),
          );
  }
}
