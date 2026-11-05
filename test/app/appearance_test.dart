import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('app follows OS appearance and preserves system text scaling', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => const Text('probe'))],
    );
    addTearDown(router.dispose);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(store),
          goRouterProvider.overrideWithValue(router),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('probe'))).brightness,
      Brightness.light,
    );
    expect(
      MediaQuery.textScalerOf(tester.element(find.text('probe'))).scale(10),
      20,
    );
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('probe'))).brightness,
      Brightness.dark,
    );
  });
}
