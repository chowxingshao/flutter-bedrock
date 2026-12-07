import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_app.dart';
import 'package:flutter_bedrock/catalog/catalog_examples.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  testWidgets('catalog runs without initializing app services', (tester) async {
    await tester.pumpWidget(const CatalogApp());
    await tester.pumpAndSettle();
    expect(find.text('Actions'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Legacy examples'));
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  for (final section in CatalogSection.values) {
    testWidgets('shared ${section.name} catalog renders on a narrow phone', (
      tester,
    ) async {
      await pumpApp(
        tester,
        CatalogExamples(section: section, title: section.name),
        surfaceSize: const Size(390, 844),
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      for (var step = 0; step < 6; step++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -500));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
