import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/navigation.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/features/items/analytics/items_events.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_loading_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_area.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_unsaved_changes_guard.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_async_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ItemFormScreen extends ConsumerStatefulWidget {
  const ItemFormScreen({this.item, super.key});
  final Item? item;
  @override
  ConsumerState<ItemFormScreen> createState() => _ItemFormState();
}

class _ItemFormState extends ConsumerState<ItemFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.item?.name,
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.item?.description,
  );
  late String _status = widget.item?.status == 'archived'
      ? 'archived'
      : 'active';
  bool _saving = false;
  String? _errorCode;
  Set<String> _rejectedFields = {};

  void _clearField(String field) {
    if (_rejectedFields.contains(field)) {
      setState(() {
        _rejectedFields.remove(field);
      });
    }
  }

  late final ({String name, String description, String status}) _initial;

  ({String name, String description, String status}) get _values => (
    name: _name.text.trim(),
    description: _description.text,
    status: _status,
  );

  bool get _isDirty => _values != _initial;

  void _onEdit() => setState(() {});

  @override
  void initState() {
    super.initState();
    _initial = _values;
    _name.addListener(_onEdit);
    _description.addListener(_onEdit);
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _rejectedFields = {};
      _errorCode = null;
    });
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorCode = null;
    });
    final repository = ref.read(itemsRepositoryProvider);
    final draft = ItemDraft(
      name: _name.text.trim(),
      description: _description.text,
      status: _status,
    );
    final result = widget.item == null
        ? await repository.create(draft)
        : await repository.update(widget.item!.id, draft);
    if (!mounted) return;
    switch (result) {
      case Success():
        if (widget.item == null) {
          ref.read(analyticsProvider).log(ItemsEvents.created(status: _status));
          final review = ref.read(reviewPrompterProvider);
          unawaited(
            review.recordSignificantEvent().then(
              (_) => review.maybeRequestReview(),
            ),
          );
        }
        ref.invalidate(itemsListProvider);
        final item = widget.item;
        if (item != null) ref.invalidate(itemProvider(item.id));
        context.popOrGoHome(true);
      case Failure(:final error):
        setState(() {
          _saving = false;
          _errorCode = error.code ?? 'UNKNOWN';
          _rejectedFields = error is ValidationException
              ? error.errors.keys.toSet()
              : {};
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppUnsavedChangesGuard(
      dirty: _isDirty,
      busy: _saving,
      onDiscard: () => context.popOrGoHome(),
      child: AppScaffold(
        title: widget.item == null ? l.itemsNew : l.itemsEdit,
        onBack: () => context.go(Routes.home),
        body: Form(
          key: _form,
          child: ListView(
            children: [
              AppTextField(
                controller: _name,
                label: l.itemsName,
                enabled: !_saving,
                errorText: _rejectedFields.contains('name')
                    ? l.itemsFieldInvalid
                    : null,
                onChanged: (_) => _clearField('name'),
                validator: (value) =>
                    value == null ||
                        value.trim().isEmpty ||
                        value.trim().length > 120
                    ? l.itemsNameInvalid
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextArea(
                controller: _description,
                label: l.itemsDescription,
                enabled: !_saving,
                errorText: _rejectedFields.contains('description')
                    ? l.itemsFieldInvalid
                    : null,
                onChanged: (_) => _clearField('description'),
                maxLines: 4,
                validator: (value) => (value?.length ?? 0) > 2000
                    ? l.itemsDescriptionInvalid
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AppDropdownField<String>(
                value: _status,
                label: l.itemsStatus,
                items: [
                  AppDropdownItem(value: 'active', label: l.itemsActive),
                  AppDropdownItem(value: 'archived', label: l.itemsArchived),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _status = value!),
              ),
              if (_errorCode != null && _rejectedFields.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Text(
                    _errorCode == 'ITEM_EXISTS'
                        ? l.itemsConflict
                        : l.itemsError,
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: l.itemsSave,
                isLoading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Loads the item, then shows the form. Keeps the form on screen while
/// `itemProvider` refreshes after a save.
class ItemEditRoute extends ConsumerWidget {
  const ItemEditRoute({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = itemProvider(id);
    final value = ref.watch(provider);
    final item = value.value?.value;
    if (item != null) return ItemFormScreen(item: item);
    return AppScaffold(
      title: context.l10n.itemsEdit,
      onBack: () => context.go(Routes.home),
      body: AppAsyncView<Cached<Item>>(
        value: value,
        onRetry: () => ref.invalidate(provider),
        loadingBuilder: (_) => const AppLoadingIndicator(),
        data: (_) => const SizedBox.shrink(),
      ),
    );
  }
}
