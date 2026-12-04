import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/localization/locale_controller.dart';
import 'package:flutter_bedrock/core/session/auth_status_provider.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/theme/theme_mode_controller.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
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
    final signedIn = ref.watch(authStatusProvider) == AuthStatus.authenticated;
    final authEnabled = ref.watch(authEnabledProvider);
    final backend = ref.watch(mockBackendProvider);
    final mode = ref.watch(themeModeControllerProvider);
    final locale = ref.watch(localeControllerProvider);
    return AppScaffold(
      title: l.settingsTitle,
      body: ListView(
        children: [
          AppDropdownField<ThemeMode>(
            value: mode,
            label: l.settingsTheme,
            items: [
              AppDropdownItem(
                value: ThemeMode.system,
                label: l.appearanceSystem,
              ),
              AppDropdownItem(value: ThemeMode.light, label: l.appearanceLight),
              AppDropdownItem(value: ThemeMode.dark, label: l.appearanceDark),
            ],
            onChanged: (value) {
              if (value != null) {
                ref.read(themeModeControllerProvider.notifier).setMode(value);
              }
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppDropdownField<String>(
            value: locale?.languageCode ?? 'system',
            label: l.settingsLanguage,
            items: [
              AppDropdownItem(value: 'system', label: l.languageSystem),
              AppDropdownItem(value: 'en', label: l.languageEnglish),
              AppDropdownItem(value: 'ms', label: l.languageMalay),
              AppDropdownItem(value: 'zh', label: l.languageChinese),
            ],
            onChanged: (value) => ref
                .read(localeControllerProvider.notifier)
                .setLocale(value == 'system' ? null : Locale(value!)),
          ),
          if (authEnabled) ...[
            const SizedBox(height: AppSpacing.lg),
            if (signedIn && user == null) ...[
              Text(l.settingsSignedInOffline),
              const SizedBox(height: AppSpacing.md),
            ],
            AppButton(
              label: signedIn ? l.logout : l.loginSignIn,
              onPressed: () async {
                if (signedIn) {
                  await ref.read(authRepositoryProvider).signOut();
                } else {
                  await context.push<void>(Routes.login);
                }
              },
            ),
            if (backend != null && signedIn) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: l.settingsDevExpireAccess,
                variant: AppButtonVariant.outlined,
                onPressed: backend.expireAccessTokens,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: l.settingsDevExpireSession,
                variant: AppButtonVariant.outlined,
                onPressed: backend.expireAllSessions,
              ),
            ],
          ],
        ],
      ),
    );
  }
}
