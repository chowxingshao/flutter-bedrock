import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/stories/story_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
