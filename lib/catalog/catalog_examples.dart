import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/api_scenario_example.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_badge/app_badge.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_chip/app_chip.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';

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
  int _selected = 0;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sample = l.catalogSample;
    final callback = _disabled ? null : () {};
    final children = <Widget>[
      SwitchListTile(
        title: Text(l.catalogDisabled),
        value: _disabled,
        onChanged: (v) => setState(() => _disabled = v),
      ),
      SwitchListTile(
        title: Text(l.catalogLoading),
        value: _loading,
        onChanged: (v) => setState(() => _loading = v),
      ),
    ];
    switch (widget.section) {
      case CatalogSection.actions:
        children.addAll([
          for (final variant in AppButtonVariant.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: AppButton(
                label: variant.name,
                onPressed: callback,
                variant: variant,
                isLoading: _loading,
              ),
            ),
          for (final size in AppSize.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: AppButton(
                label: size.name,
                onPressed: callback,
                size: size,
              ),
            ),
          FloatingActionButton(
            heroTag: null,
            onPressed: callback,
            tooltip: sample,
            child: const AppIcon(AppIcons.add),
          ),
        ]);
      case CatalogSection.inputs:
        children.addAll([
          TextField(
            enabled: !_disabled,
            decoration: InputDecoration(labelText: l.itemsName),
          ),
          TextField(
            enabled: !_disabled,
            obscureText: true,
            decoration: InputDecoration(labelText: l.loginPassword),
          ),
          TextField(
            enabled: !_disabled,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: sample),
          ),
          TextField(
            enabled: !_disabled,
            maxLines: 3,
            decoration: InputDecoration(labelText: l.itemsDescription),
          ),
          TextField(
            decoration: InputDecoration(
              labelText: l.itemsName,
              errorText: l.itemsNameInvalid,
            ),
          ),
          SearchBar(hintText: l.itemsSearch),
          Autocomplete<String>(
            optionsBuilder: (value) => [
              'Alpha',
              'Beta',
              'Gamma',
            ].where((s) => s.toLowerCase().contains(value.text.toLowerCase())),
          ),
          DropdownMenu<String>(
            enabled: !_disabled,
            label: Text(sample),
            dropdownMenuEntries: [DropdownMenuEntry(value: 'a', label: sample)],
          ),
        ]);
      case CatalogSection.selection:
        children.addAll([
          CheckboxListTile(
            title: Text(sample),
            value: _checked,
            onChanged: _disabled ? null : (v) => setState(() => _checked = v!),
          ),
          SwitchListTile(
            title: Text(sample),
            value: _checked,
            onChanged: _disabled ? null : (v) => setState(() => _checked = v),
          ),
          RadioGroup<int>(
            groupValue: _selected,
            onChanged: (v) => setState(() => _selected = v!),
            child: Column(
              children: [
                RadioListTile<int>(
                  value: 0,
                  title: Text(l.itemsActive),
                  enabled: !_disabled,
                ),
                RadioListTile<int>(
                  value: 1,
                  title: Text(l.itemsArchived),
                  enabled: !_disabled,
                ),
              ],
            ),
          ),
          Slider(
            value: _value,
            onChanged: _disabled ? null : (v) => setState(() => _value = v),
          ),
          RangeSlider(
            values: RangeValues(0, _value),
            onChanged: _disabled ? null : (v) => setState(() => _value = v.end),
          ),
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, label: Text(l.itemsActive)),
              ButtonSegment(value: 1, label: Text(l.itemsArchived)),
            ],
            selected: {_selected},
            onSelectionChanged: _disabled
                ? null
                : (v) => setState(() => _selected = v.first),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final tone in AppTone.values)
                AppChip(label: tone.name, tone: tone),
              FilterChip(
                label: Text(sample),
                selected: _checked,
                onSelected: _disabled
                    ? null
                    : (v) => setState(() => _checked = v),
              ),
            ],
          ),
          AppButton(
            label: l.catalogDate,
            onPressed: _disabled
                ? null
                : () => showDatePicker(
                    context: context,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  ),
          ),
          AppButton(
            label: l.catalogTime,
            onPressed: _disabled
                ? null
                : () => showTimePicker(
                    context: context,
                    initialTime: TimeOfDay.now(),
                  ),
          ),
          AppButton(
            label: l.catalogRange,
            onPressed: _disabled
                ? null
                : () => showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  ),
          ),
        ]);
      case CatalogSection.surfaces:
        children.addAll([
          Card(
            child: ListTile(
              title: Text(sample),
              subtitle: Text(l.itemsDescription),
            ),
          ),
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(sample),
            ),
          ),
          const Divider(),
          const CircleAvatar(child: AppIcon(AppIcons.profile)),
          AppBadge.count(3, child: const AppIcon(AppIcons.chat)),
          ExpansionTile(
            title: Text(sample),
            children: [ListTile(title: Text(l.itemsDescription))],
          ),
        ]);
      case CatalogSection.navigation:
        children.addAll([
          NavigationBar(
            selectedIndex: _selected,
            onDestinationSelected: (v) => setState(() => _selected = v),
            destinations: [
              NavigationDestination(
                icon: const AppIcon(AppIcons.home),
                label: l.itemsTitle,
              ),
              NavigationDestination(
                icon: const AppIcon(AppIcons.settings),
                label: l.settingsTitle,
              ),
            ],
          ),
          SizedBox(
            height: 180,
            child: NavigationRail(
              selectedIndex: _selected,
              onDestinationSelected: (v) => setState(() => _selected = v),
              destinations: [
                NavigationRailDestination(
                  icon: const AppIcon(AppIcons.home),
                  label: Text(l.itemsTitle),
                ),
                NavigationRailDestination(
                  icon: const AppIcon(AppIcons.settings),
                  label: Text(l.settingsTitle),
                ),
              ],
            ),
          ),
          DefaultTabController(
            length: 2,
            child: TabBar(
              tabs: [
                Tab(text: l.itemsTitle),
                Tab(text: l.settingsTitle),
              ],
            ),
          ),
          NavigationDrawer(
            selectedIndex: _selected,
            onDestinationSelected: (v) => setState(() => _selected = v),
            children: [
              NavigationDrawerDestination(
                icon: const AppIcon(AppIcons.home),
                label: Text(l.itemsTitle),
              ),
              NavigationDrawerDestination(
                icon: const AppIcon(AppIcons.settings),
                label: Text(l.settingsTitle),
              ),
            ],
          ),
        ]);
      case CatalogSection.overlays:
        children.addAll([
          AppButton(
            label: l.catalogDialog,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(sample),
                content: Text(l.itemsDescription),
                actions: [
                  AppButton(
                    label: l.itemsCancel,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
          ),
          AppButton(
            label: l.catalogSheet,
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (context) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(sample),
                ),
              ),
            ),
          ),
          PopupMenuButton<int>(
            tooltip: sample,
            itemBuilder: (_) => [PopupMenuItem(value: 0, child: Text(sample))],
          ),
          Tooltip(
            message: l.catalogTooltip,
            child: const AppIcon(AppIcons.info),
          ),
        ]);
      case CatalogSection.feedback:
        children.addAll([
          const LinearProgressIndicator(),
          const Center(child: CircularProgressIndicator()),
          AppButton(
            label: l.catalogSnackbar,
            onPressed: () => ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(sample))),
          ),
          MaterialBanner(
            content: Text(sample),
            actions: [AppButton(label: l.itemsCancel, onPressed: () {})],
          ),
          Text(l.itemsEmpty),
          Text(l.itemsError),
        ]);
      case CatalogSection.lists:
        children.addAll([
          for (var i = 0; i < 3; i++)
            ListTile(
              leading: const AppIcon(AppIcons.profile),
              title: Text('$sample ${i + 1}'),
              subtitle: Text(l.itemsDescription),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                DataColumn(label: Text(l.itemsName)),
                DataColumn(label: Text(l.itemsStatus)),
              ],
              rows: [
                DataRow(
                  cells: [
                    DataCell(Text(sample)),
                    DataCell(Text(l.itemsActive)),
                  ],
                ),
              ],
            ),
          ),
          AppButton(label: l.itemsMore, onPressed: callback),
        ]);
      case CatalogSection.api:
        children.add(const ApiScenarioExample());
      case CatalogSection.attachments:
        children.addAll([
          Text(l.catalogAttachmentHelp),
          const ListTile(
            leading: AppIcon(AppIcons.download),
            title: Text('example.pdf'),
            subtitle: Text('PDF · 24 KB'),
          ),
        ]);
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final child in children)
            Padding(padding: const EdgeInsets.only(bottom: 16), child: child),
        ],
      ),
    );
  }
}
