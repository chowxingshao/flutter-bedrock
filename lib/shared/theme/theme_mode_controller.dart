import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final themeModeControllerProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

class ThemeModeController extends Notifier<ThemeMode> {
  static const preferenceKey = 'flutter_bedrock.theme_mode';
  @override
  ThemeMode build() {
    final stored = ref.read(keyValueStoreProvider).getString(preferenceKey);
    return ThemeMode.values.where((mode) => mode.name == stored).firstOrNull ??
        ThemeMode.system;
  }

  Future<void> setMode(ThemeMode mode) async {
    await ref.read(keyValueStoreProvider).setString(preferenceKey, mode.name);
    state = mode;
  }
}
