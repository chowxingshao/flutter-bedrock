import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/navigation.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/features/items/presentation/widgets/saved_data_banner.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_loading_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_snack_bar.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_async_view.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ItemDetailScreen extends ConsumerStatefulWidget {
  const ItemDetailScreen({required this.id, super.key});
  final String id;
  @override
  ConsumerState<ItemDetailScreen> createState() => _DetailState();
}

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
    return AppScaffold(
      title: l.itemsTitle,
      onBack: () => context.go(Routes.home),
      body: AppAsyncView<Cached<Item>>(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        loadingBuilder: (_) => const AppLoadingIndicator(),
        data: (entry) {
          final item = entry.value;
          return AppListView(
            children: [
              SavedDataBanner(
                cachedAt: entry.cachedAt,
                revalidateError: entry.revalidateError,
                onRetry: () => ref.invalidate(provider),
              ),
              Text(item.name, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.md),
              Text(item.description),
              const SizedBox(height: AppSpacing.md),
              Text(item.status == 'active' ? l.itemsActive : l.itemsArchived),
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
    );
  }
}
