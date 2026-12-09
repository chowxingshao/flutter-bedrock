import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/debug/debug_drawer_host.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Taps on the stand-in app's widgets, to prove they stay reachable.
class HostAppTaps {
  int home = 0;
  int fab = 0;
}

/// A pumped [DebugDrawerHost] over a two-route app (`/` Home with its own
/// bottom-end FAB, `/next` Next).
typedef PumpedHost = ({GoRouter router, KeyValueStore store, HostAppTaps taps});

/// Pumps [DebugDrawerHost] the way `App` mounts it: in `MaterialApp.router`'s
/// builder, above `AppGate` (off unless [overrides] turn gates on) and the
/// router. [overrides] gets the store, seeded from [preferences].
Future<PumpedHost> pumpDebugDrawerHost(
  WidgetTester tester, {
  required List<Override> Function(KeyValueStore store) overrides,
  Map<String, Object> preferences = const {},
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1,
}) async {
  SharedPreferences.setMockInitialValues(preferences);
  final store = await KeyValueStore.create();
  final taps = HostAppTaps();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => taps.home++,
              child: const Text('Home'),
            ),
          ),
          floatingActionButton: FloatingActionButton(
            key: const ValueKey('app-fab'),
            onPressed: () => taps.fab++,
            child: const Text('+'),
          ),
        ),
      ),
      GoRoute(
        path: '/next',
        builder: (_, _) => const Scaffold(body: Center(child: Text('Next'))),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides(store),
      child: MaterialApp.router(
        theme: AppTheme.forBrightness(Brightness.light),
        darkTheme: AppTheme.forBrightness(Brightness.dark),
        themeMode: themeMode,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: DebugDrawerHost(
            backButtonDispatcher: router.backButtonDispatcher,
            child: AppGate(
              navigatorKey: router.routerDelegate.navigatorKey,
              backButtonDispatcher: router.backButtonDispatcher,
              child: child!,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (router: router, store: store, taps: taps);
}

/// Taps the drawer tab labelled [label] (a panel may repeat the word),
/// scrolling the tab strip to it first.
Future<void> tapDrawerTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(label),
  );
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}
