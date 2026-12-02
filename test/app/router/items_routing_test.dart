import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

/// One item per page, three in total; page 2 fails the first time.
class _PagedItems implements ItemRepository {
  var _failedOnce = false;

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) async {
    if (page == 2 && !_failedOnce) {
      _failedOnce = true;
      return const Failure(NetworkException('offline'));
    }
    return Success(
      PageSlice(
        items: [
          Item(
            id: '$page',
            name: 'Row $page',
            description: '',
            status: 'active',
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
          ),
        ],
        total: 3,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('filters are restored from the URL', (tester) async {
    await pumpRouter(tester, '/home?q=Desk&status=active');
    expect(find.text('Desk lamp'), findsOneWidget);
    expect(find.text('Notebook'), findsNothing);
    expect(
      find.descendant(of: find.byType(TextField), matching: find.text('Desk')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(AppDropdownField<String>),
        matching: find.text('Active'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a status-only URL filters the list and sets the dropdown', (
    tester,
  ) async {
    // The mock backend seeds only active items.
    await pumpRouter(tester, '/home?status=archived');
    expect(find.text('No items yet'), findsOneWidget);
    expect(find.text('Desk lamp'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppDropdownField<String>),
        matching: find.text('Archived'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('searching rewrites the URL without a history entry', (
    tester,
  ) async {
    final router = await pumpRouter(tester, '/home');
    await tester.enterText(find.byType(TextField).first, 'Note');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home?q=Note');
    expect(router.canPop(), isFalse);
    expect(find.text('Notebook'), findsOneWidget);
    expect(find.text('Desk lamp'), findsNothing);
  });

  testWidgets('Back from detail keeps the filters', (tester) async {
    final router = await pumpRouter(tester, '/home?q=Desk');
    await tester.tap(find.text('Desk lamp'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/items/1');
    router.pop();
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home?q=Desk');
    expect(find.text('Desk lamp'), findsOneWidget);
    expect(find.text('Notebook'), findsNothing);
  });

  testWidgets('load more appends, shows a failure, and retries', (
    tester,
  ) async {
    await pumpRouter(tester, '/home', items: _PagedItems());
    expect(find.text('Row 1'), findsOneWidget);
    await tester.ensureVisible(find.text('Load more'));
    await tester.pump(); // lay out the new scroll offset before tapping
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.text('Row 2'), findsNothing);
    await tester.ensureVisible(find.text('Retry'));
    await tester.pump(); // lay out the new scroll offset before tapping
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Row 2'), findsOneWidget);
  });
}
