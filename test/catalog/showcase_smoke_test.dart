import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_showcases.dart';
import 'package:flutter_bedrock/catalog/story_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import 'story_harness.dart';

void main() {
  test('the catalog has showcases', () {
    expect(catalogShowcases, isNotEmpty);
  });

  for (final showcase in catalogShowcases) {
    testWidgets('${showcase.name} builds without exceptions', (tester) async {
      usePhoneView(tester);
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(
          catalogTestFrame(
            textScale: scale,
            home: ShowcasePage(showcase: showcase),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          tester.takeException(),
          isNull,
          reason: '${showcase.name} (text x$scale)',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    });
  }
}
