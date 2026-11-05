import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/localization/locale_controller.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_color_scheme.dart';
import 'package:flutter_bedrock/shared/theme/app_font_family.dart';
import 'package:flutter_bedrock/shared/theme/color_scheme_controller.dart';
import 'package:flutter_bedrock/shared/theme/font_controller.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/utils/app_haptics.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';
import 'package:flutter_bedrock/shared/widgets/app_section/app_section.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/settings/app_settings_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

/// The Settings tab — wires the template's generic, already-included
/// controllers so theming, i18n, and sign-out all work out of the box:
/// theme-world picker ([colorSchemeControllerProvider]), font picker
/// ([fontControllerProvider]), language picker ([localeControllerProvider]),
/// and a "Sign out" row calling [SessionManager.signOut].
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colorScheme = ref.watch(colorSchemeControllerProvider);
    final font = ref.watch(fontControllerProvider);
    final locale = ref.watch(localeControllerProvider);

    Future<void> signOut() async {
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.logout,
        message: l10n.settingsLogoutConfirm,
        confirmLabel: l10n.logout,
        destructive: true,
      );
      if (!confirmed) return;
      await ref.read(sessionManagerProvider).signOut();
    }

    return AppScaffold(
      title: l10n.settingsTitle,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSection(
            title: l10n.settingsTheme,
            child: AppSettingsRow.navigation(
              icon: AppIcons.themeColor,
              label: l10n.settingsTheme,
              value: colorScheme.label,
              onTap: () => _showThemePicker(context, ref),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppSection(
            title: l10n.settingsFont,
            child: AppSettingsRow.navigation(
              icon: AppIcons.font,
              label: l10n.settingsFont,
              value: font == AppFontFamily.system
                  ? l10n.fontSystemDefault
                  : font.label,
              onTap: () => _showFontPicker(context, ref),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppSection(
            title: l10n.settingsLanguage,
            child: AppSettingsRow.navigation(
              icon: AppIcons.language,
              label: l10n.settingsLanguage,
              value: _localeLabel(l10n, locale),
              onTap: () => _showLanguagePicker(context, ref),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppSettingsRow.action(label: l10n.logout, onTap: signOut),
        ],
      ),
    );
  }

  String _localeLabel(AppLocalizations l10n, Locale? locale) {
    return switch (locale?.languageCode) {
      'en' => l10n.languageEnglish,
      'ms' => l10n.languageMalay,
      'zh' => l10n.languageChinese,
      _ => l10n.languageSystem,
    };
  }

  Future<void> _showThemePicker(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.l10n.settingsTheme,
                  style: context.appText.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                const _ThemePickerBody(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showFontPicker(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.l10n.settingsFont,
                style: context.appText.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              const _FontPickerBody(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showLanguagePicker(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.l10n.settingsLanguage,
                style: context.appText.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              const _LanguagePickerBody(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Theme-world picker body: a small grid of swatches, ticked when selected.
class _ThemePickerBody extends ConsumerWidget {
  const _ThemePickerBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(colorSchemeControllerProvider);

    void choose(AppColorScheme scheme) {
      ref.read(colorSchemeControllerProvider.notifier).select(scheme);
      AppHaptics.selection();
      Navigator.of(context).pop();
    }

    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.lg,
      children: [
        for (final scheme in AppColorScheme.values)
          _WorldSwatch(
            scheme: scheme,
            selected: scheme == current,
            onTap: () => choose(scheme),
          ),
      ],
    );
  }
}

/// One tappable theme-world preview: a small rounded-rect card gradient-filled
/// with that world's own background, with its own border and a dot of its
/// accent — ringed + ticked when selected.
class _WorldSwatch extends StatelessWidget {
  const _WorldSwatch({
    required this.scheme,
    required this.selected,
    required this.onTap,
  });

  final AppColorScheme scheme;
  final bool selected;
  final VoidCallback onTap;

  static const double _width = 76;
  static const double _height = 58;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final world = scheme.colors;
    return AppPressable.ink(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: _width,
            height: _height,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md + 2),
              border: Border.all(
                color: selected ? colors.textPrimary : Colors.transparent,
                width: 2,
              ),
            ),
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md - 1),
                    border: Border.all(color: world.border),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [world.background, world.backgroundSecondary],
                    ),
                  ),
                ),
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: world.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: world.background, width: 2),
                    ),
                  ),
                ),
                if (selected)
                  Positioned(
                    left: 5,
                    top: 5,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: world.textPrimary,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: AppIcon(
                          AppIcons.check,
                          size: 10,
                          color: world.background,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            scheme.label,
            style: context.appText.labelSmall.copyWith(
              color: selected ? colors.textPrimary : colors.textSecondary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Font picker body: a list of fonts, each previewed in its own family.
class _FontPickerBody extends ConsumerWidget {
  const _FontPickerBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final current = ref.watch(fontControllerProvider);

    void choose(AppFontFamily family) {
      ref.read(fontControllerProvider.notifier).select(family);
      AppHaptics.selection();
      Navigator.of(context).pop();
    }

    final baseStyle = context.appText.bodyLarge;
    TextStyle previewStyle(AppFontFamily family) {
      final googleName = family.googleName;
      return googleName == null
          ? baseStyle
          : GoogleFonts.getFont(googleName, textStyle: baseStyle);
    }

    Widget option(AppFontFamily family) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        family == AppFontFamily.system ? l10n.fontSystemDefault : family.label,
        style: previewStyle(family),
      ),
      trailing: current == family
          ? AppIcon(AppIcons.check, color: context.appColors.primary)
          : null,
      enableFeedback: false,
      onTap: () => choose(family),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [for (final family in AppFontFamily.values) option(family)],
    );
  }
}

/// Language picker body: System / English / Bahasa Malaysia / Chinese.
class _LanguagePickerBody extends ConsumerWidget {
  const _LanguagePickerBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final current = ref.watch(localeControllerProvider)?.languageCode;

    void choose(String? code) {
      ref
          .read(localeControllerProvider.notifier)
          .setLocale(code == null ? null : Locale(code));
      AppHaptics.selection();
      Navigator.of(context).pop();
    }

    Widget option(String label, String? code) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: current == code
          ? AppIcon(AppIcons.check, color: context.appColors.primary)
          : null,
      enableFeedback: false,
      onTap: () => choose(code),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        option(l10n.languageSystem, null),
        option(l10n.languageEnglish, 'en'),
        option(l10n.languageMalay, 'ms'),
        option(l10n.languageChinese, 'zh'),
      ],
    );
  }
}
