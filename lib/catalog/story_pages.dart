import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_examples.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/catalog_showcases.dart';
import 'package:flutter_bedrock/catalog/stories/story_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';

void _open(BuildContext context, Widget page) => Navigator.push<void>(
  context,
  MaterialPageRoute(builder: (_) => page),
);

/// One family: its stories sorted by widget name, then its showcases.
class CatalogFamilyPage extends StatelessWidget {
  const CatalogFamilyPage({
    required this.section,
    required this.title,
    this.stories,
    super.key,
  });

  final CatalogSection section;
  final String title;

  /// Defaults to [catalogStories]; tests pass their own.
  final List<WidgetStory>? stories;

  @override
  Widget build(BuildContext context) {
    final family = [
      for (final story in stories ?? catalogStories)
        if (story.family == section) story,
    ]..sort((a, b) => a.name.compareTo(b.name));
    return AppScaffold(
      title: title,
      padding: EdgeInsets.zero,
      body: AppListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          for (final story in family)
            AppListTile(
              title: story.name,
              subtitle: story.note,
              onTap: () => _open(context, StoryPage(story: story)),
            ),
          for (final showcase in catalogShowcases)
            if (showcase.family == section)
              AppListTile(
                title: showcase.name,
                onTap: () => _open(context, ShowcasePage(showcase: showcase)),
              ),
          // Temporary: removed in Task 7, once every example is a story.
          AppListTile(
            title: 'Legacy examples',
            onTap: () => _open(
              context,
              CatalogExamples(section: section, title: title),
            ),
          ),
        ],
      ),
    );
  }
}

/// Every state of one story, top to bottom.
class StoryPage extends StatelessWidget {
  const StoryPage({required this.story, super.key});

  final WidgetStory story;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: story.name,
    padding: EdgeInsets.zero,
    body: AppListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (story.note case final note?)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(note),
          ),
        for (final state in story.states) StoryStatePreview(state: state),
      ],
    ),
  );
}

/// One state: its name, then the state inside a card. The smoke test pumps
/// this same frame.
class StoryStatePreview extends StatelessWidget {
  const StoryStatePreview({required this.state, super.key});

  final StoryState state;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(state.name, style: context.appText.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        AppCard(child: Builder(builder: state.builder)),
      ],
    ),
  );
}

/// A showcase on its own page.
class ShowcasePage extends StatelessWidget {
  const ShowcasePage({required this.showcase, super.key});

  final CatalogShowcase showcase;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: showcase.name,
    padding: EdgeInsets.zero,
    body: AppListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [Builder(builder: showcase.builder)],
    ),
  );
}
