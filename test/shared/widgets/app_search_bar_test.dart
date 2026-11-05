import 'package:flutter_bedrock/shared/widgets/app_search/app_search_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

void main() {
  testWidgets('omits the filter button when onFilterPressed is null', (
    tester,
  ) async {
    await pumpApp(
      tester,
      Scaffold(
        body: AppSearchBar(hintText: 'Search', onChanged: (_) {}),
      ),
    );

    expect(find.byTooltip('Sort & filter'), findsNothing);
  });

  testWidgets('shows the filter button and fires onFilterPressed when tapped', (
    tester,
  ) async {
    var pressed = 0;
    await pumpApp(
      tester,
      Scaffold(
        body: AppSearchBar(
          hintText: 'Search',
          onChanged: (_) {},
          onFilterPressed: () => pressed++,
        ),
      ),
    );

    await tester.tap(find.byTooltip('Sort & filter'));
    expect(pressed, 1);
  });

  testWidgets('shows a status dot on the filter icon when hasActiveFilters', (
    tester,
  ) async {
    await pumpApp(
      tester,
      Scaffold(
        body: AppSearchBar(
          hintText: 'Search',
          onChanged: (_) {},
          onFilterPressed: () {},
          hasActiveFilters: true,
        ),
      ),
    );

    // AppBadge.wrap() renders straight to Flutter's Badge - it never appears
    // in the tree as an AppBadge widget itself.
    final badge = tester.widget<Badge>(find.byType(Badge));
    expect(badge.isLabelVisible, isTrue);
  });

  testWidgets('typing shows the clear button, which fires onChanged("")', (
    tester,
  ) async {
    final changes = <String>[];
    await pumpApp(
      tester,
      Scaffold(
        body: AppSearchBar(hintText: 'Search', onChanged: changes.add),
      ),
    );
    changes.clear(); // drop the on-mount sync call

    await tester.enterText(find.byType(TextField), 'annual');
    await tester.pump(const Duration(milliseconds: 350));
    expect(changes, ['annual']);

    await tester.tap(find.byTooltip('Clear'));
    await tester.pump();
    expect(changes, ['annual', '']);
  });
}
