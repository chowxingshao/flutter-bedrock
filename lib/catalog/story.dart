import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';

/// One shared widget's entry in the catalog: the named states it can take.
///
/// Register every story in `lib/catalog/stories/story_registry.dart`;
/// `test/catalog/story_coverage_test.dart` fails when a widget in
/// `lib/shared/widgets` has none (docs/component-catalog.md).
class WidgetStory {
  const WidgetStory({
    required this.type,
    required this.family,
    required this.states,
    this.covers = const [],
    this.note,
  });

  /// The shared widget this story documents, for example `AppButton`.
  final Type type;

  /// The catalog family the story is listed under.
  final CatalogSection family;

  /// At least one; names unique within the story.
  final List<StoryState> states;

  /// Closely related shared widgets this story also shows, such as
  /// `AppRangeSlider` on the `AppSlider` story.
  final List<Type> covers;

  /// Optional one-line developer note shown under the title.
  final String? note;

  /// The widget's class name, without type arguments.
  String get name => storyTypeName(type);
}

/// One named look of a story's widget.
class StoryState {
  const StoryState(this.name, this.builder, {this.golden = false});

  /// 'Default', 'Disabled', 'Loading', ... Letters, digits and spaces only:
  /// golden file names are built from it.
  final String name;

  /// Builds the state. Return a `StatefulBuilder` for interactive demos.
  final WidgetBuilder builder;

  /// Whether the state also gets a Linux golden (docs/testing.md). It must
  /// settle (no endless spinner or shimmer) and need no Riverpod providers:
  /// goldens are pumped with `pumpGolden`.
  final bool golden;
}

/// [type]'s class name without type arguments:
/// `AppDropdownField<dynamic>` becomes `AppDropdownField`.
String storyTypeName(Type type) => type.toString().split('<').first;

/// Stacks [children] full-width with a small gap after each, the usual
/// layout for a state that shows several variants.
Widget storyColumn(List<Widget> children) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (final child in children)
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: child,
      ),
  ],
);
