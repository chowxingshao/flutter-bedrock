import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/route_policy.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/app/screens/route_not_found_screen.dart';
import 'package:flutter_bedrock/app/screens/settings_screen.dart';
import 'package:flutter_bedrock/app/shell/main_shell.dart';
import 'package:flutter_bedrock/app/shell/shell_branch_container.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/navigation/push_back_controller.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_detail_screen.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_form_screen.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/items_screen.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Whether sign-in is on. A provider so router tests can turn it on without
/// loading `Env`.
final authEnabledProvider = Provider<bool>(
  (ref) => Env.maybeInstance?.capabilities.auth ?? false,
);

/// Public reference screens; the mock backend enforces optional write permissions.
final goRouterProvider = Provider<GoRouter>(
  (ref) => GoRouter(
    initialLocation: Routes.home,
    refreshListenable: ref.watch(sessionManagerProvider),
    errorBuilder: (_, _) => const RouteNotFoundScreen(),
    redirect: (context, state) {
      final uri = state.uri;
      // A deep link can arrive as `bedrock://app/items/1` or
      // `https://<host>/items/1`; route on its path and query only. Leading
      // slashes collapse to one, so `bedrock://app//evil.com/x` becomes
      // `/evil.com/x` rather than a location with an `evil.com` host.
      if (uri.hasScheme || uri.hasAuthority) {
        return Uri(
          path: uri.path.replaceFirst(RegExp('^/*'), '/'),
          query: uri.query.isEmpty ? null : uri.query,
        ).toString();
      }
      return bedrockRedirect(
        location: uri,
        authEnabled: ref.read(authEnabledProvider),
        signedIn: ref.read(sessionManagerProvider).isAuthenticated,
        permissions: ref.read(sessionManagerProvider).currentUser?.roles ?? {},
        sessionExpired:
            ref.read(sessionManagerProvider).lastSignOutReason ==
            SignOutReason.expired,
      );
    },
    observers: [PushBackRouteObserver(ref.watch(pushBackControllerProvider))],
    routes: [
      // Routes pushed over the shell. `tool/generate.dart feature` inserts
      // its GoRoutes above the `bedrock:anchor` line; keep it
      // (docs/generators.md).
      // bedrock:anchor routes
      GoRoute(
        path: Routes.itemNew,
        name: Routes.itemNewName,
        builder: (_, _) => const ItemFormScreen(),
      ),
      GoRoute(
        path: Routes.item,
        name: Routes.itemName,
        builder: (_, state) => ItemDetailScreen(
          id: state.pathParameters['id']!,
          initialName: switch (state.extra) {
            final String name => name,
            _ => null,
          },
        ),
      ),
      GoRoute(
        path: Routes.itemEdit,
        name: Routes.itemEditName,
        builder: (_, state) => ItemEditRoute(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/forbidden',
        builder: (context, _) => AppScaffold(
          title: context.l10n.itemsTitle,
          onBack: () => context.go(Routes.home),
          body: Text(context.l10n.itemsForbidden),
        ),
      ),
      GoRoute(path: Routes.splash, redirect: (_, _) => Routes.home),
      GoRoute(
        path: Routes.login,
        name: Routes.loginName,
        redirect: (_, _) => ref.read(authEnabledProvider) ? null : Routes.home,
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
                builder: (_, state) => ItemsScreen(
                  query: ItemQuery.codec.decode(state.uri.queryParameters),
                ),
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
