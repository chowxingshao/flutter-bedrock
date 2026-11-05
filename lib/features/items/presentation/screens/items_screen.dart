import 'package:flutter/material.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_detail_screen.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ItemsScreen extends ConsumerWidget {
  const ItemsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final state = ref.watch(itemsControllerProvider);
    final controller = ref.read(itemsControllerProvider.notifier);
    return AppScaffold(
      title: l.itemsTitle,
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            AppButton(
              label: l.itemsNew,
              onPressed: () async {
                await context.push<bool>('/items/new');
                await controller.refresh();
              },
            ),
            const SizedBox(height: 16),
            TextField(
              decoration: InputDecoration(labelText: l.itemsSearch),
              onChanged: (value) => controller.setQuery(
                search: value,
                status: state.query.status,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: state.query.status ?? 'all',
              decoration: InputDecoration(labelText: l.itemsStatus),
              items: [
                DropdownMenuItem(value: 'all', child: Text(l.itemsAll)),
                DropdownMenuItem(value: 'active', child: Text(l.itemsActive)),
                DropdownMenuItem(
                  value: 'archived',
                  child: Text(l.itemsArchived),
                ),
              ],
              onChanged: (value) => controller.setQuery(
                search: state.query.search,
                status: value == 'all' ? null : value,
              ),
            ),
            const SizedBox(height: 8),
            if (state.loading) const LinearProgressIndicator(),
            if (state.error != null) ...[
              Text(l.itemsError),
              AppButton(label: l.itemsRetry, onPressed: controller.refresh),
            ],
            if (!state.loading && state.error == null && state.items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l.itemsEmpty),
              ),
            for (final item in state.items)
              Card(
                child: ListTile(
                  title: Text(item.name),
                  subtitle: Text(
                    item.status == 'active' ? l.itemsActive : l.itemsArchived,
                  ),
                  onTap: () async {
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => ItemDetailScreen(id: item.id),
                      ),
                    );
                    await controller.refresh();
                  },
                ),
              ),
            if (state.items.length < state.total)
              AppButton(
                label: l.itemsMore,
                onPressed: state.loading ? null : controller.loadNextPage,
              ),
          ],
        ),
      ),
    );
  }
}
