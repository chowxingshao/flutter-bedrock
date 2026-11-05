import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/shared/theme/app_color_scheme.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'color_scheme_controller.g.dart';

/// Selects the active theme world ([AppColorScheme]) and persists the choice.
/// `App` threads this into `MaterialApp.theme` — there is no separate
/// light/dark axis; each world already carries its own brightness.
///
/// Defaults to [AppColorScheme.sage] (the template's default look).
@Riverpod(keepAlive: true)
class ColorSchemeController extends _$ColorSchemeController {
  @override
  AppColorScheme build() {
    final stored = ref
        .read(keyValueStoreProvider)
        .getString(PrefKeys.themeColor);
    for (final scheme in AppColorScheme.values) {
      if (scheme.name == stored) return scheme;
    }
    return AppColorScheme.sage;
  }

  /// Selects [scheme] and persists it.
  Future<void> select(AppColorScheme scheme) async {
    await ref
        .read(keyValueStoreProvider)
        .setString(PrefKeys.themeColor, scheme.name);
    state = scheme;
  }
}
