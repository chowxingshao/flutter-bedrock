import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/route_guards.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/app/screens/settings_screen.dart';
import 'package:flutter_bedrock/app/shell/main_shell.dart';
import 'package:flutter_bedrock/app/shell/shell_branch_container.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/navigation/push_back_controller.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_form_screen.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/items_screen.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Public reference screens; the mock backend enforces optional write permissions.
final goRouterProvider = Provider<GoRouter>(
  (ref) => GoRouter(
    initialLocation: Routes.home,
    refreshListenable: ref.watch(sessionManagerProvider),
    redirect: (context, state) => bedrockRedirect(
      location: state.uri.path,
      authEnabled: Env.maybeInstance?.capabilities.auth ?? false,
      signedIn: ref.read(sessionManagerProvider).isAuthenticated,
      permissions: ref.read(sessionManagerProvider).currentUser?.roles ?? {},
    ),
    observers: [PushBackRouteObserver(ref.watch(pushBackControllerProvider))],
    routes: [
      // Routes pushed over the shell. `tool/generate.dart feature` inserts
      // its GoRoutes above the `bedrock:anchor` line; keep it
      // (docs/generators.md).
      // bedrock:anchor routes
      GoRoute(path: '/items/new', builder: (_, _) => const ItemFormScreen()),
      GoRoute(
        path: '/items/:id/edit',
        builder: (_, state) => ItemEditRoute(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/forbidden',
        builder: (context, _) => AppScaffold(
          title: context.l10n.itemsTitle,
          body: Text(context.l10n.itemsForbidden),
        ),
      ),
      GoRoute(path: Routes.splash, redirect: (_, _) => Routes.home),
      GoRoute(
        path: Routes.login,
        name: Routes.loginName,
        redirect: (_, _) => (Env.maybeInstance?.capabilities.auth ?? false)
            ? null
            : Routes.home,
        builder: (_, _) => const LoginScreen(),
      ),
      StatefulShellRoute(
        navigatorContainerBuilder: shellBranchContainer,
        builder: (_, _, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                name: Routes.homeName,
                builder: (_, _) => const ItemsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.settings,
                name: Routes.settingsName,
                builder: (_, _) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  ),
);
