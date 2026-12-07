import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/catalog/story_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

final _stories = [
  WidgetStory(
    type: Text,
    family: CatalogSection.actions,
    note: 'A note',
    states: [
      StoryState('First', (_) => const Text('first body')),
      StoryState('Second', (_) => const Text('second body')),
    ],
  ),
  WidgetStory(
    type: Icon,
    family: CatalogSection.actions,
    states: [StoryState('Only', (_) => const Text('icon body'))],
  ),
  WidgetStory(
    type: Row,
    family: CatalogSection.inputs,
    states: [StoryState('Only', (_) => const Text('row body'))],
  ),
];

void main() {
  testWidgets('a family page lists its own stories by name', (tester) async {
    await pumpApp(
      tester,
      CatalogFamilyPage(
        section: CatalogSection.actions,
        title: 'Actions',
        stories: _stories,
      ),
    );
    expect(find.text('Icon'), findsOneWidget);
    expect(find.text('Text'), findsOneWidget);
    expect(find.text('Row'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Icon')).dy,
      lessThan(tester.getTopLeft(find.text('Text')).dy),
    );
  });

  testWidgets('a story page shows the note and every state', (tester) async {
    await pumpApp(
      tester,
      CatalogFamilyPage(
        section: CatalogSection.actions,
        title: 'Actions',
        stories: _stories,
      ),
    );
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(find.text('A note'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
    expect(find.text('first body'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('second body'), findsOneWidget);
  });

  testWidgets('the motion family lists its showcase', (tester) async {
    await pumpApp(
      tester,
      const CatalogFamilyPage(
        section: CatalogSection.motion,
        title: 'Motion',
        stories: [],
      ),
    );
    expect(find.text('Motion engine'), findsOneWidget);
    await tester.tap(find.text('Motion engine'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('motion-sample')), findsOneWidget);
  });
}
