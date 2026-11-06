import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('application and catalog reuse existing shared UI components', () {
    final replacements = {
      'TextField': 'AppTextField / AppSearchBar',
      'TextFormField': 'AppTextField',
      'DropdownButtonFormField': 'AppDropdownField',
      'DropdownMenu': 'AppDropdownField',
      'CheckboxListTile': 'AppCheckbox',
      'SwitchListTile': 'AppSwitch',
      'SearchBar': 'AppSearchBar',
      'Card': 'AppCard',
      'CircleAvatar': 'AppAvatar',
      'AlertDialog': 'AppConfirmDialog / AppCustomDialog',
      'PopupMenuButton': 'AppMenu',
      'ListTile': 'AppListTile',
      'Slider': 'AppSlider',
      'RangeSlider': 'AppRangeSlider',
      'RadioGroup': 'AppRadioGroup',
      'RadioListTile': 'AppRadioGroup',
      'SegmentedButton': 'AppSegmentedButton',
      'FilterChip': 'AppFilterChip',
      'Divider': 'AppDivider',
      'Tooltip': 'AppTooltip',
      'ExpansionTile': 'AppExpansionTile',
      'NavigationBar': 'AppNavigationBar',
      'NavigationRail': 'AppNavigationRail',
      'NavigationDrawer': 'AppNavigationDrawer',
      'DataTable': 'AppTable',
      'PaginatedDataTable': 'AppPaginatedTable',
      'TabBar': 'AppTabs',
      'MaterialBanner': 'AppBanner',
      'LinearProgressIndicator': 'AppProgressIndicator',
      'CircularProgressIndicator': 'AppLoadingIndicator / AppProgressIndicator',
      'FloatingActionButton': 'AppFloatingActionButton',
      'Autocomplete': 'AppAutocomplete',
      'CalendarDatePicker': 'AppCalendar',
    };
    final violations = <String>[];
    for (final root in ['lib/app', 'lib/features', 'lib/catalog']) {
      for (final file in Directory(
        root,
      ).listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        final source = file.readAsStringSync();
        for (final entry in replacements.entries) {
          final pattern = RegExp(
            r'\b' + entry.key + r'(?:<[^>]+>)?(?:\.\w+)?\s*\(',
          );
          if (pattern.hasMatch(source)) {
            violations.add(
              '${file.path}: use ${entry.value} instead of ${entry.key}',
            );
          }
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
