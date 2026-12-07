import 'package:flutter_test/flutter_test.dart';

import 'screen_cases.dart';

// Pumps every screen golden case without comparing images, so the cases are
// checked on every OS (screens_golden_test.dart compares on Linux only). A
// layout overflow or any other framework error fails the test.
void main() {
  for (final screen in screenCases) {
    for (final variant in ScreenVariant.values) {
      testWidgets('${screen.name} ${variant.name} renders cleanly', (
        tester,
      ) async {
        await pumpCase(tester, screen, variant);
        expect(tester.takeException(), isNull);
        expect(screen.marker(), findsWidgets);
      });
    }
  }
}
