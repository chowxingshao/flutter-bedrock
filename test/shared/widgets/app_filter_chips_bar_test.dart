import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/app_chip/app_chip.dart';
import 'package:flutter_bedrock/shared/widgets/app_filter_chips/app_filter_chips_bar.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

void main() {
  testWidgets('renders nothing for an empty filter list', (tester) async {
    await pumpApp(
      tester,
      const Scaffold(body: AppFilterChipsBar(filters: [])),
    );

    expect(find.byType(AppChip), findsNothing);
    expect(find.byType(SizedBox), findsWidgets);
  });

  testWidgets('renders one chip per filter, with its label', (tester) async {
    await pumpApp(
      tester,
      const Scaffold(
        body: AppFilterChipsBar(
          filters: [
            AppFilterChip(label: 'Issues'),
            AppFilterChip(label: 'Sort: Newest'),
          ],
        ),
      ),
    );

    expect(find.text('Issues'), findsOneWidget);
    expect(find.text('Sort: Newest'), findsOneWidget);
  });

  testWidgets('tapping a chip body fires onTap', (tester) async {
    var taps = 0;
    await pumpApp(
      tester,
      Scaffold(
        body: AppFilterChipsBar(
          filters: [AppFilterChip(label: 'Issues', onTap: () => taps++)],
        ),
      ),
    );

    await tester.tap(find.text('Issues'));
    expect(taps, 1);
  });

  testWidgets('tapping the remove (x) fires onRemoved, not onTap', (
    tester,
  ) async {
    var removed = 0;
    var tapped = 0;
    await pumpApp(
      tester,
      Scaffold(
        body: AppFilterChipsBar(
          filters: [
            AppFilterChip(
              label: 'Sort: Newest',
              onTap: () => tapped++,
              onRemoved: () => removed++,
            ),
          ],
        ),
      ),
    );

    // The delete affordance is a Huge Icons glyph (not Material's Icons.close),
    // so it isn't findable via byIcon — its tooltip (AppChip's
    // deleteButtonTooltipMessage) is the reliable hook.
    await tester.tap(find.byTooltip('Remove Sort: Newest'));
    expect(removed, 1);
    expect(tapped, 0);
  });

  test('hasClearable is true only when some filter is removable', () {
    expect(
      const <AppFilterChip>[AppFilterChip(label: 'Mode')].hasClearable,
      isFalse,
    );
    expect(
      [AppFilterChip(label: 'Sort', onRemoved: () {})].hasClearable,
      isTrue,
    );
  });
}
