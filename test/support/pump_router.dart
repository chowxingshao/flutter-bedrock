import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/features/auth/data/demo_auth_repository.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSecureStorage extends Mock implements SecureStorage {}

/// Pumps the real [App] and router, then goes to [location] (`null` stays on
/// the router's initial location, `/home`). Items come from
/// the in-memory mock backend (Desk lamp, Notebook, Travel mug) unless
/// [items] is given. The session starts signed out unless [session] is given
/// (for example one already authenticated).
/// [preferences] seeds the stored preferences the app reads at startup (theme mode, locale).
/// [overrides] are applied last (for example app gate fakes).
Future<GoRouter> pumpRouter(
  WidgetTester tester,
  String? location, {
  ItemRepository? items,
  bool authEnabled = false,
  SessionManager? session,
  Map<String, Object> preferences = const {},
  List<Override> overrides = const [],
}) async {
  SharedPreferences.setMockInitialValues(preferences);
  final store = await KeyValueStore.create();
  final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
    ..httpClientAdapter = MockDioAdapter(MockBackend());
  final sessionManager = session ?? SessionManager(_MockSecureStorage());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        sessionManagerProvider.overrideWithValue(sessionManager),
        authRepositoryProvider.overrideWithValue(
          DemoAuthRepository(BaseApi(dio), sessionManager),
        ),
        authEnabledProvider.overrideWithValue(authEnabled),
        itemsRepositoryProvider.overrideWithValue(
          items ?? ItemRepositoryImpl(BaseApi(dio)),
        ),
        ...overrides,
      ],
      child: const App(),
    ),
  );
  final router = ProviderScope.containerOf(
    tester.element(find.byType(App)),
  ).read(goRouterProvider);
  if (location != null) router.go(location);
  await tester.pumpAndSettle();
  return router;
}

/// The location on screen, including a route pushed over the shell
/// (`currentConfiguration.uri` keeps the base location after a `push`).
/// On the not-found page `router.state` has no match and throws, so this
/// falls back to `currentConfiguration.uri`.
String currentLocation(GoRouter router) {
  try {
    return router.state.uri.toString();
  } on Object {
    return router.routerDelegate.currentConfiguration.uri.toString();
  }
}

/// Delivers [link] the way the engine does when the OS opens the app.
Future<void> openLink(WidgetTester tester, String link) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': link, 'state': null}),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}
