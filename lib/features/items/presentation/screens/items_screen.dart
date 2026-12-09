import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/navigation/url_query.dart';
import 'package:flutter_bedrock/core/remote_config/config_value_provider.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/features/items/config/items_config.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/features/items/presentation/item_hero_tag.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/app_search/app_search_bar.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_progress_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_saved_data_banner.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_async_view.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The Items list. Its filter comes from the URL (`/home?q=…&status=…`);
/// changing a filter rewrites the URL, which rebuilds this screen with the
/// new [query].
class ItemsScreen extends ConsumerWidget {
  const ItemsScreen({this.query = const ItemQuery(), super.key});

  final ItemQuery query;

  /// `go` keeps this tab's page (and the search field's focus) and adds no
  /// history entry, so Back does not step through keystrokes.
  void _setQuery(BuildContext context, ItemQuery next) {
    if (next == query) return;
    context.go(locationWith(Routes.home, ItemQuery.codec.encode(next)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final provider = itemsListProvider(query);
    final controller = ref.read(provider.notifier);
    return AppScaffold(
      title: l.itemsTitle,
      // One scroll view, so the filters scroll with large text and the
      // keyboard open.
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: AppListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (ref.watchConfig(ItemsConfig.createEnabled)) ...[
              AppButton(
                label: l.itemsNew,
                onPressed: () => context.pushNamed(Routes.itemNewName),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            AppSearchBar(
              hintText: l.itemsSearch,
              initialValue: query.search,
              onChanged: (value) => _setQuery(
                context,
                ItemQuery(search: value, status: query.status),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppDropdownField<String>(
              value: query.status ?? 'all',
              label: l.itemsStatus,
              items: [
                AppDropdownItem(value: 'all', label: l.itemsAll),
                AppDropdownItem(value: 'active', label: l.itemsActive),
                AppDropdownItem(value: 'archived', label: l.itemsArchived),
              ],
              onChanged: (value) => _setQuery(
                context,
                ItemQuery(
                  search: query.search,
                  status: value == 'all' ? null : value,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppAsyncView<PagedList<Item>>(
              value: ref.watch(provider),
              onRetry: controller.refresh,
              loadingBuilder: (_) => const AppProgressIndicator(),
              data: (list) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSavedDataBanner(
                    cachedAt: list.cachedAt,
                    revalidateError: list.revalidateError,
                    onRetry: controller.refresh,
                  ),
                  if (list.items.isEmpty)
                    AppEmptyState(title: l.itemsEmpty)
                  else ...[
                    for (final item in list.items) _ItemRow(item: item),
                    _LoadMoreFooter(
                      list: list,
                      onLoadMore: controller.loadMore,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: AppListTile(
          title: item.name,
          titleHeroTag: itemNameHeroTag(item.id),
          subtitle: item.status == 'active' ? l.itemsActive : l.itemsArchived,
          onTap: () => context.pushNamed(
            Routes.itemName,
            pathParameters: {'id': item.id},
            extra: item.name,
          ),
        ),
      ),
    );
  }
}

class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter({required this.list, required this.onLoadMore});

  final PagedList<Item> list;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (list.loadMoreError != null) {
      return AppErrorView(
        exception: list.loadMoreError,
        onRetry: onLoadMore,
        retryLabel: l.actionRetry,
      );
    }
    if (list.isLoadingMore) return const AppProgressIndicator();
    if (!list.hasMore) return const SizedBox.shrink();
    return AppButton(label: l.itemsMore, onPressed: onLoadMore);
  }
}
