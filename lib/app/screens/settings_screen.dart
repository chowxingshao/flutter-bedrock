import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/localization/locale_controller.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/theme_mode_controller.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Minimal preferences; branding is a developer configuration, not a product feature.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final user = ref.watch(currentUserProvider);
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
          if (Env.maybeInstance?.capabilities.auth ?? false) ...[
            const SizedBox(height: 24),
            AppButton(
              label: user == null ? l.loginSignIn : l.logout,
              onPressed: () async {
                if (user == null) {
                  await context.push<void>(Routes.login);
                } else {
                  await ref.read(authRepositoryProvider).signOut();
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}
