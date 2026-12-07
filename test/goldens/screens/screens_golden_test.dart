@Tags(['golden'])
library;

import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden_harness.dart';
import 'screen_cases.dart';

void main() {
  group('screen goldens', () {
    for (final screen in screenCases) {
      for (final variant in ScreenVariant.values) {
        testWidgets('${screen.name} ${variant.name}', (tester) async {
          await pumpCase(tester, screen, variant);
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(App),
            matchesGoldenFile('goldens/${screen.name}_${variant.name}.png'),
          );
        });
      }
    }
  }, skip: goldenSkipReason);
}
