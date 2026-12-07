import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/stories/story_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_test/flutter_test.dart';

import '../goldens/stories/story_golden_names.dart';

final _stateName = RegExp(r'^[A-Za-z0-9 ]+$');

/// Everything wrong with [stories]: duplicate types, empty stories, and state
/// names that are duplicated or not file-safe.
List<String> storyRegistryProblems(List<WidgetStory> stories) {
  final problems = <String>[];
  final types = <String>{};
  for (final story in stories) {
    if (!types.add(story.name)) {
      problems.add('${story.name} has more than one story.');
    }
    if (story.states.isEmpty) problems.add('${story.name} has no states.');
    final names = <String>{};
    for (final state in story.states) {
      if (!_stateName.hasMatch(state.name)) {
        problems.add(
          '${story.name}: state "${state.name}" may use only letters, digits '
          'and spaces.',
        );
      }
      if (!names.add(state.name)) {
        problems.add('${story.name}: state "${state.name}" appears twice.');
      }
    }
  }
  return problems;
}

Widget _empty(BuildContext context) => const SizedBox();

void main() {
  test('the registry is valid', () {
    final problems = storyRegistryProblems(catalogStories);
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  test('storyRegistryProblems finds every kind of problem', () {
    final problems = storyRegistryProblems([
      const WidgetStory(
        type: Text,
        family: CatalogSection.actions,
        states: [StoryState('A', _empty), StoryState('A', _empty)],
      ),
      const WidgetStory(
        type: Text,
        family: CatalogSection.actions,
        states: [StoryState('Bad-name', _empty)],
      ),
      const WidgetStory(type: Row, family: CatalogSection.actions, states: []),
    ]);
    expect(problems, [
      'Text: state "A" appears twice.',
      'Text has more than one story.',
      'Text: state "Bad-name" may use only letters, digits and spaces.',
      'Row has no states.',
    ]);
  });

  test('storyTypeName drops type arguments', () {
    expect(storyTypeName(Text), 'Text');
    expect(storyTypeName(List<int>), 'List');
  });

  test('snakeCase and storyGoldenFile', () {
    expect(snakeCase('AppIconButton'), 'app_icon_button');
    expect(snakeCase('With subtitle'), 'with_subtitle');
    expect(
      storyGoldenFile(
        const WidgetStory(
          type: Text,
          family: CatalogSection.actions,
          states: [StoryState('With icon', _empty)],
        ),
        const StoryState('With icon', _empty),
        Brightness.dark,
      ),
      'text_with_icon_dark.png',
    );
  });

  test('golden file names are unique within each story', () {
    for (final story in catalogStories) {
      final byFile = <String, List<String>>{};
      for (final state in story.states) {
        byFile
            .putIfAbsent(
              storyGoldenFile(story, state, Brightness.light),
              () => [],
            )
            .add(state.name);
      }
      for (final entry in byFile.entries) {
        expect(
          entry.value,
          hasLength(1),
          reason:
              '${story.name}: states ${entry.value.map((n) => '"$n"').join(' and ')} '
              'share the golden file name ${entry.key}.',
        );
      }
    }
  });

  test('every story golden belongs to a golden state', () {
    final expected = {
      for (final story in catalogStories)
        for (final state in story.states)
          if (state.golden)
            for (final brightness in Brightness.values)
              storyGoldenFile(story, state, brightness),
    };
    final dir = Directory('test/goldens/stories/goldens');
    final actual = {
      if (dir.existsSync())
        for (final file in dir.listSync().whereType<File>())
          if (file.path.endsWith('.png')) file.uri.pathSegments.last,
    };
    final stale = actual.difference(expected);
    expect(
      stale,
      isEmpty,
      reason:
          'Delete these from test/goldens/stories/goldens/ (no golden '
          'state uses them): ${stale.join(', ')}',
    );
  });

  test('a few states opt into goldens', () {
    expect(
      catalogStories.expand((s) => s.states).where((s) => s.golden),
      hasLength(5),
    );
  });
}
