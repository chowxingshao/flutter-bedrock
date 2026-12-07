import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/stories/story_registry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'story_harness.dart';

void main() {
  test('the catalog has stories', () {
    expect(catalogStories, isNotEmpty);
  });

  for (final story in catalogStories) {
    group(story.name, () {
      for (final state in story.states) {
        testWidgets(state.name, (tester) async {
          for (final (brightness, scale) in storyVariants) {
            await pumpStoryState(
              tester,
              state,
              brightness: brightness,
              textScale: scale,
            );
            expect(
              tester.takeException(),
              isNull,
              reason:
                  '${story.name} / ${state.name} '
                  '(${brightness.name}, text x$scale)',
            );
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(seconds: 1));
          }
        });
      }
    });
  }
}
