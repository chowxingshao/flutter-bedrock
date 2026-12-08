import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';

/// The whole-app layout shared by the force-update and maintenance screens:
/// no app bar, a centred state that scrolls in short slots, and the mock-only
/// Reset demo button under the main action.
class GateLayout extends StatelessWidget {
  const GateLayout({
    required this.icon,
    required this.tone,
    required this.title,
    required this.message,
    this.action,
    this.onResetDemo,
    super.key,
  });

  final AppIconData icon;
  final AppTone tone;
  final String title;
  final String message;
  final Widget? action;
  final VoidCallback? onResetDemo;

  @override
  Widget build(BuildContext context) {
    final reset = onResetDemo;
    return AppScaffold(
      body: AppEmptyState(
        icon: icon,
        tone: tone,
        title: title,
        message: message,
        action: action == null && reset == null
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ?action,
                  if (reset != null) ...[
                    if (action != null) const SizedBox(height: AppSpacing.sm),
                    AppButton(
                      label: context.l10n.appGateResetDemo,
                      variant: AppButtonVariant.outlined,
                      fullWidth: false,
                      onPressed: reset,
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
