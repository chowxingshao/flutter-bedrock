import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/app/screens/settings_screen.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/force_update_screen.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/maintenance_screen.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_detail_screen.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_form_screen.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_gate_fakes.dart';
import '../golden_harness.dart';

/// How one screen is captured. Locale and text-scale variants are light only.
enum ScreenVariant {
  light(Brightness.light, 'en', 1),
  dark(Brightness.dark, 'en', 1),
  text2x(Brightness.light, 'en', 2),
  ms(Brightness.light, 'ms', 1),
  zh(Brightness.light, 'zh', 1);

  const ScreenVariant(this.brightness, this.localeCode, this.textScale);

  final Brightness brightness;
  final String localeCode;
  final double textScale;
}

/// One screen or state under golden test.
class ScreenCase {
  const ScreenCase({
    required this.name,
    required this.location,
    required this.marker,
    this.authEnabled = false,
    this.items,
    this.overrides,
    this.then,
  });

  /// File name stem: `goldens/<name>_<variant>.png`.
  final String name;
  final String location;

  /// Proves the intended screen is showing.
  final Finder Function() marker;
  final bool authEnabled;

  /// Replaces the Items repository; null keeps the mock backend's items.
  final ItemRepository Function()? items;

  /// Extra provider overrides (for example app gate fakes).
  final List<Override> Function()? overrides;

  /// Runs after the pump, before the capture (for example a submit).
  final Future<void> Function(WidgetTester tester)? then;
}

/// Pumps [screen] in [variant], then runs its [ScreenCase.then].
Future<void> pumpCase(
  WidgetTester tester,
  ScreenCase screen,
  ScreenVariant variant,
) async {
  await pumpScreenGolden(
    tester,
    screen.location,
    brightness: variant.brightness,
    localeCode: variant.localeCode,
    textScale: variant.textScale,
    authEnabled: screen.authEnabled,
    items: screen.items?.call(),
    overrides: screen.overrides?.call() ?? const [],
  );
  await screen.then?.call(tester);
}

/// A repository whose list always returns [result]. Other calls are not used
/// by the list screen.
class _ListResult implements ItemRepository {
  _ListResult(this.result);

  final Result<PageSlice<Item>> result;

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) async => result;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _submitEmptyForm(WidgetTester tester) async {
  final save = find
      .descendant(
        of: find.byType(ItemFormScreen),
        matching: find.byType(AppButton),
      )
      .last;
  await tester.ensureVisible(save);
  await tester.tap(save);
  await tester.pumpAndSettle();
}

/// A form field showing a validation message.
Finder _fieldWithError() => find.byWidgetPredicate(
  (widget) => widget is InputDecorator && widget.decoration.errorText != null,
  description: 'a field showing a validation error',
);

final screenCases = <ScreenCase>[
  ScreenCase(
    name: 'login',
    location: Routes.login,
    authEnabled: true,
    marker: () => find.byType(LoginScreen),
  ),
  ScreenCase(
    name: 'items_list',
    location: Routes.home,
    marker: () => find.text('Desk lamp'),
  ),
  ScreenCase(
    name: 'items_empty',
    location: Routes.home,
    items: () => _ListResult(
      const Success(PageSlice<Item>(items: [], total: 0)),
    ),
    marker: () => find.byType(AppEmptyState),
  ),
  ScreenCase(
    name: 'items_error',
    location: Routes.home,
    items: () => _ListResult(
      const Failure(NetworkException('Network unreachable')),
    ),
    marker: () => find.byType(AppErrorView),
  ),
  ScreenCase(
    name: 'item_form_new',
    location: Routes.itemNew,
    marker: () => find.byType(ItemFormScreen),
  ),
  const ScreenCase(
    name: 'item_form_invalid',
    location: Routes.itemNew,
    marker: _fieldWithError,
    then: _submitEmptyForm,
  ),
  ScreenCase(
    name: 'item_detail',
    location: Routes.itemPath('1'),
    marker: () => find.byType(ItemDetailScreen),
  ),
  ScreenCase(
    name: 'settings',
    location: Routes.settings,
    marker: () => find.byType(SettingsScreen),
  ),
  ScreenCase(
    name: 'gate_force_update',
    location: Routes.home,
    overrides: () => gateOverrides(
      repository: FakePolicyRepository(
        Success(policy(min: '2.0.0', store: 'https://example.com/store')),
      ),
    ),
    marker: () => find.byType(ForceUpdateScreen),
  ),
  ScreenCase(
    name: 'gate_maintenance',
    location: Routes.home,
    overrides: () => gateOverrides(
      repository: FakePolicyRepository(Success(policy(maintenance: true))),
    ),
    marker: () => find.byType(MaintenanceScreen),
  ),
];
