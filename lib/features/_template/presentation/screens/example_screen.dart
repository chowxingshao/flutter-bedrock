import 'package:flutter_bedrock/features/_template/domain/entities/example.dart';
import 'package:flutter_bedrock/features/_template/presentation/controllers/example_controller.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_async_view.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reference screen showing the canonical way to render an async controller:
/// [AppAsyncView] over the [AsyncValue] for loading / error / empty / data, so
/// the screen also inherits the shared fade-through content transition for
/// free. Not wired into the router — it's a pattern to copy when building
/// real feature screens.
class ExampleScreen extends ConsumerWidget {
  const ExampleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(exampleControllerProvider);
    final controller = ref.read(exampleControllerProvider.notifier);

    return AppScaffold(
      title: 'Examples',
      body: AppAsyncView<List<Example>>(
        value: state,
        onRetry: controller.refresh,
        onRefresh: controller.refresh,
        isEmpty: (items) => items.isEmpty,
        emptyBuilder: (context) => const AppEmptyState(
          title: 'No examples yet',
          message: 'Items from the backend will appear here.',
        ),
        data: (items) => RefreshIndicator(
          onRefresh: controller.refresh,
          child: AppListView.builder(
            itemCount: items.length,
            itemBuilder: (context, i) => ListTile(
              title: Text(items[i].name),
              subtitle: Text('ID: ${items[i].id}'),
            ),
          ),
        ),
      ),
    );
  }
}
