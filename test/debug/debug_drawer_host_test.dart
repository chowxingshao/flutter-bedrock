import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/debug/debug_drawer.dart';
import 'package:flutter_bedrock/debug/debug_drawer_host.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/maintenance_screen.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart' hide LogLevel;

import '../support/app_gate_fakes.dart';
import 'support/debug_drawer_overrides.dart';
import 'support/pump_debug_drawer_host.dart';

const _tabs = ['Environment', 'Logs', 'Session', 'Services', 'Actions'];

final Finder _button = find.byKey(debugDrawerButtonKey);

void main() {
  var exits = 0;

  setUp(() {
    exits = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemNavigator.pop') exits++;
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  /// A 400x800 phone with uneven safe-area insets.
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(
      left: 10,
      top: 30,
      right: 20,
      bottom: 40,
    );
    addTearDown(tester.view.reset);
  }

  Future<PumpedHost> pump(
    WidgetTester tester, {
    Map<String, Object> preferences = const {},
    ThemeMode themeMode = ThemeMode.light,
    double textScale = 1,
  }) {
    phone(tester);
    return pumpDebugDrawerHost(
      tester,
      preferences: preferences,
      themeMode: themeMode,
      textScale: textScale,
      overrides: (store) => debugDrawerTestOverrides(store: store),
    );
  }

  Future<void> openDrawer(WidgetTester tester) async {
    await tester.tap(_button);
    await tester.pumpAndSettle();
  }

  Future<void> closeDrawer(WidgetTester tester) async {
    await tester.tap(find.byKey(debugDrawerCloseKey));
    await tester.pumpAndSettle();
  }

  testWidgets('the button opens the five tabs and Close hides them', (
    tester,
  ) async {
    final host = await pump(tester);
    expect(_button, findsOneWidget);
    expect(find.byType(DebugDrawer), findsNothing);

    // Taps beside the button still reach the app.
    await tester.tap(find.text('Home'));
    await tester.tap(find.byKey(const ValueKey('app-fab')));
    expect(host.taps.home, 1);
    expect(host.taps.fab, 1);

    await openDrawer(tester);
    expect(find.byType(DebugDrawer), findsOneWidget);
    for (final tab in _tabs) {
      expect(find.text(tab), findsWidgets, reason: tab);
    }
    expect(_button, findsNothing, reason: 'the drawer covers the screen');

    await closeDrawer(tester);
    expect(find.byType(DebugDrawer), findsNothing);
    expect(find.text('Environment'), findsNothing);
    expect(_button, findsOneWidget);
    await tester.tap(find.text('Home'));
    expect(host.taps.home, 2);
  });

  testWidgets('the default position is the start edge, clear of the FAB', (
    tester,
  ) async {
    await pump(tester);
    final button = tester.getRect(_button);
    expect(button.left, 10 + AppSpacing.sm);
    expect(button.top, greaterThanOrEqualTo(30 + AppSpacing.sm));
    expect(button.bottom, lessThanOrEqualTo(800 - 40 - AppSpacing.sm));
    expect(
      button.overlaps(tester.getRect(find.byKey(const ValueKey('app-fab')))),
      isFalse,
    );
  });

  testWidgets('a drag snaps to the nearer edge and is remembered', (
    tester,
  ) async {
    final host = await pump(tester);
    final before = tester.getRect(_button);

    await tester.drag(_button, const Offset(300, -100));
    await tester.pumpAndSettle();

    final after = tester.getRect(_button);
    expect(after.right, 400 - 20 - AppSpacing.sm);
    expect(after.top, lessThan(before.top));
    expect(after.top, greaterThanOrEqualTo(30 + AppSpacing.sm));
    expect(find.byType(DebugDrawer), findsNothing, reason: 'a drag is no tap');
    final stored = host.store.getString(DebugPrefKeys.buttonPosition);
    expect(stored, startsWith('end:'));

    // Dragged far past the top: it stays inside the safe area.
    await tester.drag(_button, const Offset(-50, -2000));
    await tester.pumpAndSettle();
    expect(tester.getRect(_button).top, 30 + AppSpacing.sm);
    expect(tester.getRect(_button).right, 400 - 20 - AppSpacing.sm);
    final top = host.store.getString(DebugPrefKeys.buttonPosition);
    expect(top, 'end:0.000');

    // A new host (the next launch) starts where it was left.
    await tester.pumpWidget(const SizedBox.shrink());
    await pump(tester, preferences: {DebugPrefKeys.buttonPosition: stored!});
    final restored = tester.getRect(_button);
    expect(restored.right, 400 - 20 - AppSpacing.sm);
    expect(restored.top, moreOrLessEquals(after.top, epsilon: 1));
  });

  testWidgets('a garbled stored position falls back to the default', (
    tester,
  ) async {
    await pump(
      tester,
      preferences: {DebugPrefKeys.buttonPosition: 'sideways:NaN:x'},
    );
    expect(tester.getRect(_button).left, 10 + AppSpacing.sm);
  });

  testWidgets('back pops the drawer route, then closes it, then the router', (
    tester,
  ) async {
    final host = await pump(tester);
    unawaited(host.router.push('/next'));
    await tester.pumpAndSettle();
    expect(find.text('Next'), findsOneWidget);

    await openDrawer(tester);
    await tapDrawerTab(tester, 'Logs');
    await tester.tap(find.text('Open logs'));
    await tester.pumpAndSettle();
    expect(find.byType(TalkerScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(TalkerScreen), findsNothing);
    expect(find.byType(DebugDrawer), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DebugDrawer), findsNothing);
    expect(find.text('Next'), findsOneWidget, reason: 'the router kept it');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Next'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(exits, 0);
  });

  group('over an app gate', () {
    Future<(PumpedHost, FakePolicyRepository)> pumpGated(
      WidgetTester tester, {
      required bool maintenance,
    }) async {
      phone(tester);
      final repo = FakePolicyRepository(
        Success(policy(maintenance: maintenance)),
      );
      final host = await pumpDebugDrawerHost(
        tester,
        overrides: (store) => [
          ...debugDrawerTestOverrides(store: store, logger: false),
          ...gateOverrides(repository: repo),
        ],
      );
      return (host, repo);
    }

    testWidgets('the button is reachable over maintenance and opens', (
      tester,
    ) async {
      await pumpGated(tester, maintenance: true);
      expect(find.byType(MaintenanceScreen), findsOneWidget);
      expect(_button.hitTestable(), findsOneWidget);

      await openDrawer(tester);
      expect(find.byType(DebugDrawer), findsOneWidget);

      // Back closes the drawer first; then the gate exits the app.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(DebugDrawer), findsNothing);
      expect(exits, 0);
      expect(find.byType(MaintenanceScreen), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(exits, 1);
    });

    testWidgets('a gate that appears while open does not take back from it', (
      tester,
    ) async {
      final (_, repo) = await pumpGated(tester, maintenance: false);
      await openDrawer(tester);

      repo.result = Success(policy(maintenance: true));
      await ProviderScope.containerOf(
        tester.element(find.byType(DebugDrawerHost)),
      ).read(appGateProvider.notifier).retry();
      await tester.pumpAndSettle();
      expect(find.byType(DebugDrawer), findsOneWidget, reason: 'on top');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(exits, 0);
      expect(find.byType(DebugDrawer), findsNothing);
      expect(find.byType(MaintenanceScreen), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(exits, 1);
    });
  });

  testWidgets('Hide bug button until restart closes the drawer for good', (
    tester,
  ) async {
    final host = await pump(tester);
    unawaited(host.router.push('/next'));
    await tester.pumpAndSettle();
    await openDrawer(tester);
    await tapDrawerTab(tester, 'Actions');
    final hide = find.text('Hide bug button until restart');
    await tester.ensureVisible(hide);
    await tester.pumpAndSettle();
    await tester.tap(hide);
    await tester.pumpAndSettle();

    expect(find.byType(DebugDrawer), findsNothing);
    expect(_button, findsNothing);
    expect(
      host.store.getString(DebugPrefKeys.buttonPosition),
      isNull,
      reason: 'nothing persists',
    );

    // Back belongs to the router again.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('carries the debug tools marker', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    expect(find.bySemanticsIdentifier(debugToolsMarker), findsOneWidget);
    handle.dispose();
  });

  testWidgets('2x text in dark mode: every tab renders without errors', (
    tester,
  ) async {
    await pump(tester, themeMode: ThemeMode.dark, textScale: 2);
    await openDrawer(tester);
    for (final tab in _tabs) {
      await tapDrawerTab(tester, tab);
      expect(tester.takeException(), isNull, reason: tab);
    }
    await closeDrawer(tester);
    expect(tester.takeException(), isNull);
  });
}
