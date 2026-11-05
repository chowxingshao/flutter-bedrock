import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('catalog runs without initializing app services', (tester) async {
    await tester.pumpWidget(const CatalogApp());
    await tester.pumpAndSettle();
    expect(find.text('Actions'), findsOneWidget);
    await tester.tap(find.text('Actions'));
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
