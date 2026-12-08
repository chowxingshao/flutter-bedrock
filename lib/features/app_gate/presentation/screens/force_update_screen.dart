import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/gate_layout.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/store_launcher.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Covers the app while the installed version is below the minimum.
class ForceUpdateScreen extends ConsumerWidget {
  const ForceUpdateScreen({
    required this.storeUrl,
    this.onResetDemo,
    super.key,
  });

  final Uri? storeUrl;
  final VoidCallback? onResetDemo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final url = storeUrl;
    return GateLayout(
      icon: AppIcons.download,
      tone: AppTone.primary,
      title: l.appGateUpdateRequiredTitle,
      message: url == null
          ? l.appGateUpdateRequiredNoStore
          : l.appGateUpdateRequiredMessage,
      action: url == null
          ? null
          : AppButton(
              label: l.appGateUpdate,
              icon: AppIcons.download,
              fullWidth: false,
              onPressed: () => ref.read(storeLauncherProvider)(url),
            ),
      onResetDemo: onResetDemo,
    );
  }
}
