import 'package:flutter/material.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_detail_screen.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/app_search/app_search_bar.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_progress_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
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
            const SizedBox(height: AppSpacing.md),
            AppSearchBar(
              hintText: l.itemsSearch,
              initialValue: state.query.search,
              onChanged: (value) => controller.setQuery(
                search: value,
                status: state.query.status,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppDropdownField<String>(
              value: state.query.status ?? 'all',
              label: l.itemsStatus,
              items: [
                AppDropdownItem(value: 'all', label: l.itemsAll),
                AppDropdownItem(value: 'active', label: l.itemsActive),
                AppDropdownItem(value: 'archived', label: l.itemsArchived),
              ],
              onChanged: (value) => controller.setQuery(
                search: state.query.search,
                status: value == 'all' ? null : value,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (state.loading) const AppProgressIndicator(),
            if (state.error != null)
              AppErrorView(message: l.itemsError, onRetry: controller.refresh),
            if (!state.loading && state.error == null && state.items.isEmpty)
              AppEmptyState(title: l.itemsEmpty),
            for (final item in state.items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: AppListTile(
                    title: item.name,
                    subtitle: item.status == 'active'
                        ? l.itemsActive
                        : l.itemsArchived,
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
