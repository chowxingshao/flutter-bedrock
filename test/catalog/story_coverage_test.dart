import 'dart:io';

import 'package:flutter_bedrock/catalog/stories/story_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_test/flutter_test.dart';

import 'story_coverage.dart';
import 'story_exemptions.dart';

void main() {
  group('scanSharedWidgets', () {
    test('finds public widgets, generics, multi-line and inherited ones', () {
      final scan = scanSharedWidgets({
        'a.dart': r'''
class AppPlain extends StatelessWidget {}
class AppGeneric<T extends Object> extends StatelessWidget {}
class AppMultiLine
    extends StatefulWidget {}
class AppChild extends AppPlain {}
class _Private extends StatelessWidget {}
class AppTheme {}
class AppData extends AppTheme {}
class LoadingController extends _$LoadingController {}
class AppStyle extends ThemeExtension<AppStyle> {}
/// class AppInDoc extends StatelessWidget {}
''',
      });
      expect(scan.widgets, {
        'AppPlain',
        'AppGeneric',
        'AppMultiLine',
        'AppChild',
      });
      expect(scan.problems, isEmpty);
    });

    test('an App class with an unknown base is a problem', () {
      final scan = scanSharedWidgets({
        'b.dart': 'class AppFancy extends AnimatedWidget {}\n',
      });
      expect(scan.widgets, isEmpty);
      expect(scan.problems.single, contains('AppFancy extends AnimatedWidget'));
    });
  });

  group('storyCoverageProblems', () {
    List<String> problems({
      Set<String> widgets = const {'AppA', 'AppB', 'AppC'},
      List<({String type, List<String> covers})> stories = const [],
      Map<String, String> exemptions = const {},
    }) => storyCoverageProblems(
      sharedWidgets: widgets,
      stories: stories,
      exemptions: exemptions,
    );

    test('a story, a covers entry and an exemption each cover', () {
      expect(
        problems(
          stories: const [
            (type: 'AppA', covers: ['AppB']),
          ],
          exemptions: const {'AppC': 'Needs a session.'},
        ),
        isEmpty,
      );
    });

    test('reports every kind of problem', () {
      expect(
        problems(
          stories: const [
            (type: 'AppA', covers: ['AppA']),
            (type: 'AppC', covers: []),
            (type: 'FeatureCard', covers: []),
          ],
          exemptions: const {'AppC': 'Needs a session.', 'AppB': ' '},
        ),
        [
          'AppA is covered more than once.',
          // One message wrapped over two lines, not two list items.
          // ignore: no_adjacent_strings_in_list
          'FeatureCard has a story but is not a widget in lib/shared/widgets; '
              'feature compositions belong in their feature.',
          'AppC is exempt but also has a story; delete the exemption.',
          'AppB is exempt without a reason.',
        ],
      );
    });

    test('an uncovered widget names the fix', () {
      expect(problems(widgets: const {'AppD'}), [
        // One message wrapped over two lines, not two list items.
        // ignore: no_adjacent_strings_in_list
        'AppD has no story. Add lib/catalog/stories/<family>/app_d_story.dart '
            "and register it, list it in a related story's covers, or exempt "
            'it in test/catalog/story_exemptions.dart with a reason.',
      ]);
    });
  });

  test('every shared widget has a story', () {
    final sources = {
      for (final file
          in Directory('lib/shared/widgets')
              .listSync(recursive: true)
              .whereType<File>()
              .where(
                (f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'),
              ))
        file.path.replaceAll(r'\', '/'): file.readAsStringSync(),
    };
    final scan = scanSharedWidgets(sources);
    expect(scan.problems, isEmpty, reason: scan.problems.join('\n'));
    final problems = storyCoverageProblems(
      sharedWidgets: scan.widgets,
      stories: [
        for (final story in catalogStories)
          (type: story.name, covers: story.covers.map(storyTypeName).toList()),
      ],
      exemptions: {
        for (final MapEntry(key: type, value: reason)
            in storyExemptions.entries)
          storyTypeName(type): reason,
      },
    );
    expect(problems, isEmpty, reason: problems.join('\n'));
    expect(scan.widgets, hasLength(greaterThanOrEqualTo(69)));
  });
}
