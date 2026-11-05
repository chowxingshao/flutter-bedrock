import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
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
  Future<void> _delete() async {
    final l = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.itemsDeleteConfirm),
        actions: [
          AppButton(
            label: l.itemsCancel,
            fullWidth: false,
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.pop(context, false),
          ),
          AppButton(
            label: l.itemsDelete,
            fullWidth: false,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting = true);
    final result = await ref.read(itemsRepositoryProvider).delete(widget.id);
    if (!mounted) return;
    if (result.isSuccess) {
      Navigator.pop(context);
    } else {
      setState(() => _deleting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.itemsError)));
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
            return const Center(child: CircularProgressIndicator());
          }
          if (result case Failure()) {
            return Column(
              children: [
                Text(l.itemsError),
                AppButton(
                  label: l.itemsRetry,
                  onPressed: () => setState(
                    () => _item = ref
                        .read(itemsRepositoryProvider)
                        .get(widget.id),
                  ),
                ),
              ],
            );
          }
          final item = (result as Success<Item>).value;
          return ListView(
            children: [
              Text(item.name, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              Text(item.description),
              const SizedBox(height: 16),
              Text(item.status == 'active' ? l.itemsActive : l.itemsArchived),
              const SizedBox(height: 24),
              AppButton(
                label: l.itemsEdit,
                onPressed: _deleting
                    ? null
                    : () async {
                        await context.push<bool>(
                          '/items/${Uri.encodeComponent(item.id)}/edit',
                        );
                        if (mounted) {
                          setState(
                            () => _item = ref
                                .read(itemsRepositoryProvider)
                                .get(widget.id),
                          );
                        }
                      },
              ),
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
