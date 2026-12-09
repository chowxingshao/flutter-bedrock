import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/navigation.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/features/items/presentation/item_hero_tag.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_loading_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_saved_data_banner.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_snack_bar.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_async_view.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_text_hero.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ItemDetailScreen extends ConsumerStatefulWidget {
  const ItemDetailScreen({required this.id, this.initialName, super.key});
  final String id;

  /// The name the list already showed, so the heading (and its Hero) is there
  /// on the first frame while the item loads. Null for a deep link.
  final String? initialName;

  @override
  ConsumerState<ItemDetailScreen> createState() => _DetailState();
}

/// The most of the screen height the name heading may take before it
/// scrolls. A layout fraction, not a spacing token.
const _headingMaxHeightFactor = 0.3;

class _DetailState extends ConsumerState<ItemDetailScreen> {
  bool _deleting = false;

  Future<void> _delete() async {
    final l = context.l10n;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l.itemsDeleteConfirm,
      message: l.itemsDeleteConfirm,
      confirmLabel: l.itemsDelete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _deleting = true);
    final result = await ref.read(itemsRepositoryProvider).delete(widget.id);
    if (!mounted) return;
    if (result.isSuccess) {
      // itemProvider(id) auto-disposes with this screen; invalidating it would
      // refetch a deleted item and flash an error.
      ref.invalidate(itemsListProvider);
      context.popOrGoHome();
    } else {
      setState(() => _deleting = false);
      showAppSnackBar(context, message: l.itemsError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final provider = itemProvider(widget.id);
    final value = ref.watch(provider);
    final name = value.value?.value.name ?? widget.initialName;
    return AppScaffold(
      title: l.itemsTitle,
      onBack: () => context.go(Routes.home),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (name != null) ...[
            // Bounded and scrollable on its own: the full name stays reachable
            // at any text size, Edit and Delete stay on screen, and the hero
            // destination exists on the first frame.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight:
                    MediaQuery.sizeOf(context).height * _headingMaxHeightFactor,
              ),
              child: SingleChildScrollView(
                child: AppTextHero(
                  tag: itemNameHeroTag(widget.id),
                  text: name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Expanded(
            child: AppAsyncView<Cached<Item>>(
              value: value,
              onRetry: () => ref.invalidate(provider),
              loadingBuilder: (_) => const AppLoadingIndicator(),
              data: (entry) {
                final item = entry.value;
                return AppListView(
                  children: [
                    AppSavedDataBanner(
                      cachedAt: entry.cachedAt,
                      revalidateError: entry.revalidateError,
                      onRetry: () => ref.invalidate(provider),
                    ),
                    Text(item.description),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      item.status == 'active' ? l.itemsActive : l.itemsArchived,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: l.itemsEdit,
                      onPressed: _deleting
                          ? null
                          : () => context.pushNamed(
                              Routes.itemEditName,
                              pathParameters: {'id': item.id},
                            ),
                    ),
                    // token-ok: existing detail layout; not on the spacing scale
                    const SizedBox(height: 12),
                    AppButton(
                      label: l.itemsDelete,
                      isLoading: _deleting,
                      onPressed: _delete,
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
