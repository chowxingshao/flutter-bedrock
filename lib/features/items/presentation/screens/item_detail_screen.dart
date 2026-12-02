import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_loading_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_snack_bar.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ItemDetailScreen extends ConsumerStatefulWidget {
  const ItemDetailScreen({required this.id, super.key});
  final String id;
  @override
  ConsumerState<ItemDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<ItemDetailScreen> {
  late Future<Result<Item>> _item = ref
      .read(itemsRepositoryProvider)
      .get(widget.id);
  bool _deleting = false;
  void _reload() {
    final next = ref.read(itemsRepositoryProvider).get(widget.id);
    setState(() {
      _item = next;
    });
  }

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
      Navigator.pop(context);
    } else {
      setState(() => _deleting = false);
      showAppSnackBar(context, message: l.itemsError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppScaffold(
      title: l.itemsTitle,
      body: FutureBuilder<Result<Item>>(
        future: _item,
        builder: (context, snapshot) {
          final result = snapshot.data;
          if (result == null) {
            return const AppLoadingIndicator();
          }
          if (result case Failure()) {
            return AppErrorView(message: l.itemsError, onRetry: _reload);
          }
          final item = (result as Success<Item>).value;
          return ListView(
            children: [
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
                    : () async {
                        await context.push<bool>(
                          '/items/${Uri.encodeComponent(item.id)}/edit',
                        );
                        if (mounted) {
                          _reload();
                        }
                      },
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
