import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:talker_flutter/talker_flutter.dart' hide LogLevel;

/// Logs tab: Talker's own screen (app logs, Dio network logs, provider
/// events) on the drawer's Navigator.
class LogsPanel extends ConsumerWidget {
  const LogsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final talker = ref.watch(loggerProvider).talker;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppButton(
          label: 'Open logs',
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => TalkerScreen(talker: talker)),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'App log messages are redacted. Network logs show request URLs '
          'as sent, including query strings; request bodies and sensitive '
          'headers are never logged.',
          style: context.appText.bodySmall.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
