import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/shared/theme/theme_mode_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'obsolete preference falls back to system and explicit mode persists',
    () async {
      SharedPreferences.setMockInitialValues({
        ThemeModeController.preferenceKey: 'old-sage',
      });
      final store = await KeyValueStore.create();
      final container = ProviderContainer(
        overrides: [keyValueStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);
      expect(container.read(themeModeControllerProvider), ThemeMode.system);
      await container
          .read(themeModeControllerProvider.notifier)
          .setMode(ThemeMode.dark);
      final fresh = ProviderContainer(
        overrides: [keyValueStoreProvider.overrideWithValue(store)],
      );
      addTearDown(fresh.dispose);
      expect(fresh.read(themeModeControllerProvider), ThemeMode.dark);
    },
  );
}
