import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The Home tab — a trivial welcome placeholder. Replace this with your own
/// dashboard/landing content.
///
/// The button below pushes the `_template` example route (see
/// `features/_template`) so the feature-slice pattern this template
/// demonstrates is actually runnable/visible on a fresh checkout.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AppScaffold(
      title: l10n.appTitle,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.homeWelcome,
              textAlign: TextAlign.center,
              style: context.appText.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.homeWelcomeSubtitle,
              textAlign: TextAlign.center,
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: l10n.homeViewExample,
              onPressed: () => context.pushNamed(Routes.exampleName),
            ),
          ],
        ),
      ),
    );
  }
}
