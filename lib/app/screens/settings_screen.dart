import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/localization/locale_controller.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/theme_mode_controller.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Minimal preferences; branding is a developer configuration, not a product feature.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final mode = ref.watch(themeModeControllerProvider);
    final locale = ref.watch(localeControllerProvider);
    return AppScaffold(
      title: l.settingsTitle,
      body: ListView(
        children: [
          DropdownButtonFormField<ThemeMode>(
            initialValue: mode,
            decoration: InputDecoration(labelText: l.settingsTheme),
            items: [
              DropdownMenuItem(
                value: ThemeMode.system,
                child: Text(l.appearanceSystem),
              ),
              DropdownMenuItem(
                value: ThemeMode.light,
                child: Text(l.appearanceLight),
              ),
              DropdownMenuItem(
                value: ThemeMode.dark,
                child: Text(l.appearanceDark),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                ref.read(themeModeControllerProvider.notifier).setMode(value);
              }
            },
          ),
          const SizedBox(height: 24),
          DropdownButtonFormField<String>(
            initialValue: locale?.languageCode ?? 'system',
            decoration: InputDecoration(labelText: l.settingsLanguage),
            items: [
              DropdownMenuItem(value: 'system', child: Text(l.languageSystem)),
              DropdownMenuItem(value: 'en', child: Text(l.languageEnglish)),
              DropdownMenuItem(value: 'ms', child: Text(l.languageMalay)),
              DropdownMenuItem(value: 'zh', child: Text(l.languageChinese)),
            ],
            onChanged: (value) => ref
                .read(localeControllerProvider.notifier)
                .setLocale(value == 'system' ? null : Locale(value!)),
          ),

        ],
      ),
    );
  }
}
