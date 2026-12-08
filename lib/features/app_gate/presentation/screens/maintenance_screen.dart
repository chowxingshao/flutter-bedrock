import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/gate_layout.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Covers the app during planned maintenance (`maintenance: true`).
class MaintenanceScreen extends ConsumerWidget {
  const MaintenanceScreen({this.onResetDemo, super.key});

  final VoidCallback? onResetDemo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final checking = ref.watch(appGateProvider.select((s) => s.checking));
    return GateLayout(
      icon: AppIcons.time,
      tone: AppTone.info,
      title: l.appGateMaintenanceTitle,
      message: l.appGateMaintenanceMessage,
      action: AppButton(
        label: l.actionRetry,
        icon: AppIcons.refresh,
        fullWidth: false,
        isLoading: checking,
        onPressed: checking
            ? null
            : () => ref.read(appGateProvider.notifier).retry(),
      ),
      onResetDemo: onResetDemo,
    );
  }
}
