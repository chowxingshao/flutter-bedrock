import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'locale_controller.g.dart';

/// All locales the app ships translations for. Adding a language is a matter
/// of dropping a new `app_<code>.arb` file and appending its [Locale] here.
const supportedLocales = <Locale>[
  Locale('en'), // English
  Locale('ms'), // Bahasa Malaysia
  Locale('zh'), // Chinese (Simplified)
];

/// Holds the user's selected locale and persists it across launches.
///
/// A `null` state means "follow the device locale". The selection is stored in
/// [KeyValueStore] so it survives restarts. Wired into `MaterialApp.router`'s
/// `locale` parameter by the app shell.
@Riverpod(keepAlive: true)
class LocaleController extends _$LocaleController {
  @override
  Locale? build() {
    final code = ref.read(keyValueStoreProvider).getString(PrefKeys.localeCode);
    if (code == null) return null;
    return supportedLocales.firstWhere(
      (l) => l.languageCode == code,
      orElse: () => supportedLocales.first,
    );
  }

  /// Selects [locale] (or `null` to follow the device) and persists it.
  Future<void> setLocale(Locale? locale) async {
    final store = ref.read(keyValueStoreProvider);
    if (locale == null) {
      await store.remove(PrefKeys.localeCode);
    } else {
      await store.setString(PrefKeys.localeCode, locale.languageCode);
    }
    state = locale;
  }
}
