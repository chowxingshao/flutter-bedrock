import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/shared/theme/app_font_family.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'font_controller.g.dart';

/// Selects the active app font and persists the choice. Independent of
/// light/dark and the accent family; `App` threads this into both
/// `MaterialApp.theme` and `darkTheme`.
///
/// Defaults to [AppFontFamily.montserrat] — the app's currently shipped font
/// (`kAppFontFamily`) — so an untouched preference changes nothing.
@Riverpod(keepAlive: true)
class FontController extends _$FontController {
  @override
  AppFontFamily build() {
    final stored = ref.read(keyValueStoreProvider).getString(PrefKeys.appFont);
    for (final family in AppFontFamily.values) {
      if (family.name == stored) return family;
    }
    return AppFontFamily.montserrat;
  }

  /// Selects [family] and persists it.
  Future<void> select(AppFontFamily family) async {
    await ref
        .read(keyValueStoreProvider)
        .setString(PrefKeys.appFont, family.name);
    state = family;
  }
}
