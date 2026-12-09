import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_detail_screen.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_form_screen.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('returning from edit reloads detail without async setState', (
    tester,
  ) async {
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(MockBackend());
    final router = GoRouter(
      initialLocation: '/items/1',
      routes: [
        GoRoute(
          path: Routes.item,
          name: Routes.itemName,
          builder: (_, state) =>
              ItemDetailScreen(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: Routes.itemEdit,
          name: Routes.itemEditName,
          builder: (_, state) => ItemEditRoute(id: state.pathParameters['id']!),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          itemsRepositoryProvider.overrideWithValue(
            ItemRepositoryImpl(BaseApi(dio)),
          ),
          onlineStatusProvider.overrideWith(
            (ref) => const Stream<bool>.empty(),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.of(),
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit item'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Edited item');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Edited item'), findsOneWidget);
  });

  testWidgets(
    'a long name at 3x text in landscape: the full name scrolls into view '
    'and Edit stays reachable',
    (tester) async {
      tester.view
        ..physicalSize = const Size(640, 360)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final fullName = 'A very long item name ' * 6; // ~130 characters
      final item = Item(
        id: '1',
        name: fullName,
        description: 'Description',
        status: 'active',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      final router = GoRouter(
        initialLocation: '/items/1',
        routes: [
          GoRoute(
            path: Routes.item,
            name: Routes.itemName,
            builder: (_, state) =>
                ItemDetailScreen(id: state.pathParameters['id']!),
          ),
          GoRoute(
            path: Routes.itemEdit,
            name: Routes.itemEditName,
            builder: (_, _) => const Text('edit route'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            itemProvider('1').overrideWith((ref) => Stream.value(Cached(item))),
          ],
          child: MaterialApp.router(
            theme: AppTheme.of(),
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(3)),
              child: child!,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // The whole name is in the heading, which scrolls on its own.
      final name = find.text(fullName);
      expect(name, findsOneWidget);
      final heading = find.ancestor(
        of: name,
        matching: find.byType(SingleChildScrollView),
      );
      expect(heading, findsOneWidget);
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: heading, matching: find.byType(Scrollable)),
          )
          .position;
      expect(position.maxScrollExtent, greaterThan(0));
      await tester.drag(heading, const Offset(0, -1000));
      await tester.pumpAndSettle();
      expect(position.pixels, position.maxScrollExtent);
      expect(
        tester.getBottomLeft(name).dy,
        moreOrLessEquals(tester.getBottomLeft(heading).dy),
      );

      final edit = find.text('Edit item');
      await tester.scrollUntilVisible(
        edit,
        50,
        scrollable: find.descendant(
          of: find.byType(AppListView),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('edit route'), findsOneWidget);
    },
  );
}
