import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_button/app_icon_button.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Shared shell for the auth screens (Figma `Authentication`): the soft brand
/// bottom-glow background (from [AppScaffold]), an optional circular back button,
/// an optional [headerImage] (e.g. the Malaysia map on login), then a centred
/// [title] + [subtitle] over the screen's [children]. Scrolls when content is
/// tall / the keyboard is up.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    required this.title,
    required this.subtitle,
    required this.children,
    this.headerImage,
    this.bottomSheet,
    this.showBackButton = true,
    super.key,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  /// Optional graphic shown centred above the title (e.g. the login map).
  final Widget? headerImage;
  final Widget? bottomSheet;
  final bool showBackButton;

  @override
  Widget build(BuildContext context) {
    final text = context.appText;
    final colors = context.appColors;
    return AppScaffold(
      safeArea: false,
      padding: EdgeInsets.zero,
      bottomSheet: bottomSheet,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showBackButton)
                Align(
                  alignment: Alignment.centerLeft,
                  child: AppIconButton(
                    icon: AppIcons.back,
                    variant: AppButtonVariant.tonal,
                    tone: AppTone.secondary,
                    onPressed: () => context.goNamed(Routes.loginName),
                  ),
                ),
              if (headerImage != null) ...[
                const SizedBox(height: AppSpacing.md),
                Center(child: headerImage),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: text.displaySmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: text.bodyMedium.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xl),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
