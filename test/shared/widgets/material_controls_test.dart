import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/app_navigation/app_navigation.dart';
import 'package:flutter_bedrock/shared/widgets/app_table/app_table.dart';
import 'package:flutter_bedrock/shared/widgets/app_tabs/app_tabs.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_calendar.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_radio_group.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_slider.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

void main() {
  testWidgets(
    'shared selection controls report values and honor disabled state',
    (tester) async {
      int? selected = 0;
      double? slider;
      await pumpApp(
        tester,
        Scaffold(
          body: Column(
            children: [
              AppRadioGroup<int>(
                value: 0,
                options: const [
                  AppRadioOption(value: 0, label: 'First'),
                  AppRadioOption(value: 1, label: 'Second'),
                ],
                onChanged: (value) => selected = value,
              ),
              AppSlider(value: .2, onChanged: (value) => slider = value),
              const AppSlider(value: .5, onChanged: null),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Second'));
      expect(selected, 1);
      await tester.tap(find.byType(Slider).first);
      expect(slider, isNotNull);
      expect(tester.widget<Slider>(find.byType(Slider).last).onChanged, isNull);
    },
  );
  testWidgets('shared list tile keeps semantics and disabled behavior', (
    tester,
  ) async {
    var tapped = false;
    await pumpApp(
      tester,
      Scaffold(
        body: AppListTile(
          title: 'Record',
          subtitle: 'Description',
          enabled: false,
          onTap: () => tapped = true,
        ),
      ),
    );
    await tester.tap(find.text('Record'));
    expect(tapped, isFalse);
    expect(find.text('Description'), findsOneWidget);
  });
  testWidgets('shared tabs display selected content', (tester) async {
    await pumpApp(
      tester,
      const Scaffold(
        body: SizedBox(
          height: 300,
          child: AppTabs(
            tabs: [
              AppTab(label: 'One', child: Text('First content')),
              AppTab(label: 'Two', child: Text('Second content')),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    expect(find.text('Second content'), findsOneWidget);
  });
  testWidgets('shared dropdown changes selection through its native menu', (
    tester,
  ) async {
    String? selected;
    await pumpApp(
      tester,
      Scaffold(
        body: AppDropdownField<String>(
          label: 'Status',
          value: 'active',
          items: const [
            AppDropdownItem(value: 'active', label: 'Active'),
            AppDropdownItem(value: 'archived', label: 'Archived'),
          ],
          onChanged: (value) => selected = value,
        ),
      ),
    );
    await tester.tap(find.byType(DropdownMenu<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archived').last);
    await tester.pumpAndSettle();
    expect(selected, 'archived');
  });
  testWidgets('shared navigation reports destination changes', (tester) async {
    var selected = 0;
    await pumpApp(
      tester,
      Scaffold(
        body: AppNavigationBar(
          destinations: const [
            AppNavigationDestination(label: 'First', icon: Text('1')),
            AppNavigationDestination(label: 'Second', icon: Text('2')),
          ],
          selectedIndex: selected,
          onSelected: (value) => selected = value,
        ),
      ),
    );
    await tester.tap(find.text('Second'));
    expect(selected, 1);
  });
  testWidgets('navigation drawer labels fit at large text', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.forBrightness(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg + AppSpacing.sm,
            ),
            children: [
              SizedBox(
                height: 240,
                child: AppNavigationDrawer(
                  destinations: const [
                    AppNavigationDestination(
                      label: 'Items',
                      icon: AppIcon(AppIcons.home),
                    ),
                    AppNavigationDestination(
                      label: 'Settings',
                      icon: AppIcon(AppIcons.settings),
                    ),
                  ],
                  selectedIndex: 0,
                  onSelected: (_) {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('shared paginated table requests the next page', (tester) async {
    final source = _Rows();
    addTearDown(source.dispose);
    int? page;
    await pumpApp(
      tester,
      Scaffold(
        body: AppPaginatedTable(
          columns: const [DataColumn(label: Text('Name'))],
          source: source,
          rowsPerPage: 2,
          availableRowsPerPage: const [2],
          onPageChanged: (value) => page = value,
        ),
      ),
    );
    expect(find.text('Row 0'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    expect(page, 2);
    expect(find.text('Row 2'), findsOneWidget);
  });
  testWidgets('calendar follows externally changed dates', (tester) async {
    Widget calendar(DateTime value) => Scaffold(
      body: AppCalendar(
        value: value,
        firstDate: DateTime(2020),
        lastDate: DateTime(2030),
        onChanged: (_) {},
      ),
    );
    await pumpApp(tester, calendar(DateTime(2026, 1, 10)));
    expect(find.text('January 2026'), findsOneWidget);
    await pumpApp(tester, calendar(DateTime(2026, 6, 17)));
    expect(find.text('June 2026'), findsOneWidget);
  });
}

class _Rows extends DataTableSource {
  @override
  DataRow? getRow(int index) =>
      DataRow.byIndex(index: index, cells: [DataCell(Text('Row $index'))]);
  @override
  int get rowCount => 4;
  @override
  bool get isRowCountApproximate => false;
  @override
  int get selectedRowCount => 0;
}
