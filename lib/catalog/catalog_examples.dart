import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/api_scenario_example.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/motion_example.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_avatar/app_avatar.dart';
import 'package:flutter_bedrock/shared/widgets/app_badge/app_badge.dart';
import 'package:flutter_bedrock/shared/widgets/app_banner/app_banner.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_chip/app_chip.dart';
import 'package:flutter_bedrock/shared/widgets/app_chip/app_filter_chip.dart';
import 'package:flutter_bedrock/shared/widgets/app_choice_chips/app_choice_chips.dart';
import 'package:flutter_bedrock/shared/widgets/app_divider/app_divider.dart';
import 'package:flutter_bedrock/shared/widgets/app_expansion_tile/app_expansion_tile.dart';
import 'package:flutter_bedrock/shared/widgets/app_floating_action_button/app_floating_action_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/app_menu/app_menu.dart';
import 'package:flutter_bedrock/shared/widgets/app_navigation/app_navigation.dart';
import 'package:flutter_bedrock/shared/widgets/app_search/app_search_bar.dart';
import 'package:flutter_bedrock/shared/widgets/app_segmented_button/app_segmented_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_table/app_table.dart';
import 'package:flutter_bedrock/shared/widgets/app_tabs/app_tabs.dart';
import 'package:flutter_bedrock/shared/widgets/app_tooltip/app_tooltip.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_loading_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_offline_banner.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_progress_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_saved_data_banner.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_snack_bar.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_autocomplete.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_calendar.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_checkbox.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_date_picker.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_date_range_picker.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_date_time_picker.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_radio_group.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_slider.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_area.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_time_picker.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_bottom_sheet.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_custom_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_build_error_view.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
import 'package:skeletonizer/skeletonizer.dart';

class CatalogExamples extends StatefulWidget {
  const CatalogExamples({
    required this.section,
    required this.title,
    super.key,
  });
  final CatalogSection section;
  final String title;
  @override
  State<CatalogExamples> createState() => _CatalogExamplesState();
}

class _CatalogExamplesState extends State<CatalogExamples> {
  bool _disabled = false;
  bool _loading = false;
  bool _checked = true;
  double _value = .5;
  RangeValues _range = const RangeValues(.2, .8);
  int _selected = 0;
  DateTime? _date;
  TimeOfDay? _time;
  DateTime? _dateTime;
  DateTimeRange? _dateRange;
  final _rows = _CatalogRows();
  @override
  void dispose() {
    _rows.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sample = l.catalogSample;
    _rows.label = sample;
    final callback = _disabled ? null : () {};
    final destinations = [
      AppNavigationDestination(
        icon: const AppIcon(AppIcons.home),
        label: l.itemsTitle,
      ),
      AppNavigationDestination(
        icon: const AppIcon(AppIcons.settings),
        label: l.settingsTitle,
      ),
    ];
    final children = <Widget>[
      AppSwitch(
        label: l.catalogDisabled,
        value: _disabled,
        onChanged: (v) => setState(() => _disabled = v),
      ),
      AppSwitch(
        label: l.catalogLoading,
        value: _loading,
        onChanged: (v) => setState(() => _loading = v),
      ),
    ];
    switch (widget.section) {
      case CatalogSection.actions:
        children.addAll([
          for (final variant in AppButtonVariant.values)
            AppButton(
              label: variant.name,
              onPressed: callback,
              variant: variant,
              isLoading: _loading,
            ),
          for (final size in AppSize.values)
            AppButton(label: size.name, onPressed: callback, size: size),
          AppFloatingActionButton(
            onPressed: callback,
            tooltip: sample,
            child: const AppIcon(AppIcons.add),
          ),
        ]);
      case CatalogSection.inputs:
        children.addAll([
          AppTextField(
            enabled: !_disabled,
            label: l.itemsName,
            isRequired: true,
          ),
          AppTextField(
            enabled: !_disabled,
            obscureText: true,
            label: l.loginPassword,
          ),
          AppTextField(
            enabled: !_disabled,
            keyboardType: TextInputType.number,
            label: sample,
          ),
          AppTextArea(enabled: !_disabled, label: l.itemsDescription),
          AppTextField(label: l.itemsName, errorText: l.itemsNameInvalid),
          AppSearchBar(hintText: l.itemsSearch, onChanged: (_) {}),
          AppAutocomplete<String>(
            label: sample,
            enabled: !_disabled,
            optionsBuilder: (value) => ['Alpha', 'Beta', 'Gamma'].where(
              (option) =>
                  option.toLowerCase().contains(value.text.toLowerCase()),
            ),
          ),
          AppDropdownField<String>(
            enabled: !_disabled,
            label: sample,
            value: 'a',
            items: [AppDropdownItem(value: 'a', label: sample)],
            onChanged: (_) {},
          ),
          AppDatePicker(
            label: l.catalogDate,
            value: _date,
            enabled: !_disabled,
            onChanged: (value) => setState(() => _date = value),
          ),
          AppTimePicker(
            label: l.catalogTime,
            value: _time,
            enabled: !_disabled,
            onChanged: (value) => setState(() => _time = value),
          ),
          AppDateTimePicker(
            label: l.catalogDate,
            value: _dateTime,
            enabled: !_disabled,
            onChanged: (value) => setState(() => _dateTime = value),
          ),
          AppButton(
            label: l.catalogRange,
            onPressed: _disabled
                ? null
                : () async {
                    final picked = await showAppDateRangePicker(
                      context,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                      initialRange: _dateRange,
                    );
                    if (picked != null && mounted) {
                      setState(() => _dateRange = picked);
                    }
                  },
          ),
          AppCalendar(
            value: _date ?? DateTime.now(),
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
            onChanged: (value) => setState(() => _date = value),
          ),
        ]);
      case CatalogSection.selection:
        children.addAll([
          AppCheckbox(
            label: sample,
            value: _checked,
            onChanged: _disabled ? null : (v) => setState(() => _checked = v),
          ),
          AppSwitch(
            label: sample,
            value: _checked,
            onChanged: _disabled ? null : (v) => setState(() => _checked = v),
          ),
          AppRadioGroup<int>(
            value: _selected,
            options: [
              AppRadioOption(value: 0, label: l.itemsActive),
              AppRadioOption(value: 1, label: l.itemsArchived),
            ],
            onChanged: _disabled ? null : (v) => setState(() => _selected = v!),
          ),
          AppSlider(
            value: _value,
            onChanged: _disabled ? null : (v) => setState(() => _value = v),
          ),
          AppRangeSlider(
            values: _range,
            onChanged: _disabled ? null : (v) => setState(() => _range = v),
          ),
          AppSegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, label: Text(l.itemsActive)),
              ButtonSegment(value: 1, label: Text(l.itemsArchived)),
            ],
            selected: {_selected},
            onSelectionChanged: _disabled
                ? null
                : (v) => setState(() => _selected = v.first),
          ),
          AppChoiceChips<int>(
            options: [
              AppChoice(value: 0, label: l.itemsActive),
              AppChoice(value: 1, label: l.itemsArchived),
            ],
            selected: _selected,
            onSelected: (v) => setState(() => _selected = v),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final tone in AppTone.values)
                AppChip(label: tone.name, tone: tone),
              AppFilterChip(
                label: sample,
                selected: _checked,
                onSelected: _disabled
                    ? null
                    : (v) => setState(() => _checked = v),
              ),
            ],
          ),
        ]);
      case CatalogSection.surfaces:
        children.addAll([
          for (final variant in AppCardVariant.values)
            AppCard(
              variant: variant,
              child: AppListTile(title: sample, subtitle: l.itemsDescription),
            ),
          const AppDivider(),
          AppAvatar(name: sample),
          AppBadge.count(3, child: const AppIcon(AppIcons.chat)),
          AppExpansionTile(
            title: sample,
            children: [AppListTile(title: l.itemsDescription)],
          ),
        ]);
      case CatalogSection.navigation:
        children.addAll([
          AppNavigationBar(
            selectedIndex: _selected,
            onSelected: (v) => setState(() => _selected = v),
            destinations: destinations,
          ),
          SizedBox(
            height:
                180, // token-ok: fixed demo viewport height for the navigation rail, not spacing
            child: AppNavigationRail(
              selectedIndex: _selected,
              onSelected: (v) => setState(() => _selected = v),
              destinations: destinations,
            ),
          ),
          SizedBox(
            height:
                160, // token-ok: fixed demo viewport height for the tabs, not spacing
            child: AppTabs(
              tabs: [
                AppTab(label: l.itemsTitle, child: Text(l.itemsDescription)),
                AppTab(label: l.settingsTitle, child: Text(sample)),
              ],
            ),
          ),
          SizedBox(
            height:
                240, // token-ok: fixed demo viewport height for the navigation drawer, not spacing
            child: AppNavigationDrawer(
              selectedIndex: _selected,
              onSelected: (v) => setState(() => _selected = v),
              destinations: destinations,
            ),
          ),
        ]);
      case CatalogSection.overlays:
        children.addAll([
          AppButton(
            label: l.catalogDialog,
            onPressed: () => showAppCustomDialog<void>(
              context,
              builder: (context) => AppCustomDialog(
                title: sample,
                content: Text(l.itemsDescription),
                confirmLabel: l.itemsCancel,
                onConfirm: () => Navigator.pop(context),
              ),
            ),
          ),
          AppButton(
            label: l.catalogSheet,
            onPressed: () => showAppBottomSheet<void>(
              context,
              title: sample,
              builder: (context, controller) => Text(l.itemsDescription),
            ),
          ),
          AppMenu(
            items: [
              AppMenuItem(
                icon: AppIcons.info,
                label: sample,
                onPressed: callback,
              ),
            ],
            builder: (context, toggle) =>
                AppButton(label: sample, onPressed: toggle),
          ),
          AppTooltip(
            message: l.catalogTooltip,
            child: const AppIcon(AppIcons.info),
          ),
        ]);
      case CatalogSection.feedback:
        children.addAll([
          const AppProgressIndicator(),
          AppProgressIndicator(value: _value),
          const AppLoadingIndicator(),
          AppButton(
            label: l.catalogSnackbar,
            onPressed: () => showAppSnackBar(context, message: sample),
          ),
          AppBanner(
            message: sample,
            actions: [
              AppButton(
                label: l.itemsCancel,
                fullWidth: false,
                onPressed: () {},
              ),
            ],
          ),
          AppEmptyState(title: l.itemsEmpty),
          AppErrorView(message: l.itemsError),
          // token-ok: fixed demo frame showing the full-size build-error view
          const SizedBox(height: 260, child: AppBuildErrorView()),
          // token-ok: fixed demo frame showing the compact (row-sized) variant
          const SizedBox(height: 56, child: AppBuildErrorView()),
          const OnlineStatusScope(isOnline: false, child: AppOfflineBanner()),
          AppSavedDataBanner(
            cachedAt: DateTime.now().subtract(const Duration(hours: 2)),
            revalidateError: const NetworkException('offline'),
            onRetry: () {},
          ),
          Skeletonizer(
            enabled: _loading,
            child: AppListTile(title: sample, subtitle: l.itemsDescription),
          ),
        ]);
      case CatalogSection.lists:
        children.addAll([
          for (var i = 0; i < 3; i++)
            AppListTile(
              leading: AppAvatar(name: sample),
              title: '$sample ${i + 1}',
              subtitle: l.itemsDescription,
            ),
          AppTable(
            columns: [
              DataColumn(label: Text(l.itemsName)),
              DataColumn(label: Text(l.itemsStatus)),
            ],
            rows: [
              DataRow(
                cells: [DataCell(Text(sample)), DataCell(Text(l.itemsActive))],
              ),
            ],
          ),
          AppPaginatedTable(
            columns: [DataColumn(label: Text(l.itemsName))],
            source: _rows,
          ),
        ]);
      case CatalogSection.api:
        children.add(const ApiScenarioExample());
      case CatalogSection.motion:
        children.add(const MotionExample());
    }
    return AppScaffold(
      title: widget.title,
      padding: EdgeInsets.zero,
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          for (final child in children)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: child,
            ),
        ],
      ),
    );
  }
}

class _CatalogRows extends DataTableSource {
  String label = '';
  @override
  DataRow? getRow(int index) => index >= rowCount
      ? null
      : DataRow.byIndex(
          index: index,
          cells: [DataCell(Text('$label ${index + 1}'))],
        );
  @override
  int get rowCount => 12;
  @override
  bool get isRowCountApproximate => false;
  @override
  int get selectedRowCount => 0;
}
