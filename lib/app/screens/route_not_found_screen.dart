import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:go_router/go_router.dart';

/// Shown for a location no route matches, such as a stale deep link.
class RouteNotFoundScreen extends StatelessWidget {
  const RouteNotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: l10n.routeNotFoundTitle,
      body: AppEmptyState(
        title: l10n.routeNotFoundTitle,
        action: AppButton(
          label: l10n.routeNotFoundAction,
          onPressed: () => context.go(Routes.home),
        ),
      ),
    );
  }
}
