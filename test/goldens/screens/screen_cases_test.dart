import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screen_cases.dart';

// Pumps every screen golden case without comparing images, so the cases are
// checked on every OS (screens_golden_test.dart compares on Linux only). A
// layout overflow or any other framework error fails the test. It also proves
// each variant took effect, so a golden cannot silently capture the wrong
// theme, locale or text scale.
void main() {
  for (final screen in screenCases) {
    for (final variant in ScreenVariant.values) {
      testWidgets('${screen.name} ${variant.name} renders cleanly', (
        tester,
      ) async {
        await pumpCase(tester, screen, variant);
        expect(tester.takeException(), isNull);
        expect(screen.marker(), findsWidgets);

        final context = tester.element(find.byType(Scaffold).first);
        expect(Theme.of(context).brightness, variant.brightness);
        expect(
          Localizations.localeOf(context).languageCode,
          variant.localeCode,
        );
        expect(
          MediaQuery.textScalerOf(context).scale(10),
          10 * variant.textScale,
        );
      });
    }
  }

  testWidgets('the invalid-form marker is absent before submitting', (
    tester,
  ) async {
    final fresh = screenCases.firstWhere((c) => c.name == 'item_form_new');
    final invalid = screenCases.firstWhere(
      (c) => c.name == 'item_form_invalid',
    );
    await pumpCase(tester, fresh, ScreenVariant.light);
    expect(invalid.marker(), findsNothing);
  });
}
