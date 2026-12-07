@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/stories/story_registry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden_harness.dart';
import 'story_golden_names.dart';

void main() {
  group('story state goldens', skip: goldenSkipReason, () {
    for (final story in catalogStories) {
      for (final state in story.states.where((s) => s.golden)) {
        for (final brightness in Brightness.values) {
          testWidgets('${story.name} ${state.name} (${brightness.name})', (
            tester,
          ) async {
            await pumpGolden(
              tester,
              Builder(builder: state.builder),
              brightness: brightness,
              size: storyGoldenSize,
            );
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile(
                'goldens/${storyGoldenFile(story, state, brightness)}',
              ),
            );
          });
        }
      }
    }
  });
}
