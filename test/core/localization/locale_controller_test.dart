import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/localization/locale_controller.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockKeyValueStore extends Mock implements KeyValueStore {}

void main() {
  late _MockKeyValueStore store;

  setUp(() {
    store = _MockKeyValueStore();
    when(() => store.setString(any(), any())).thenAnswer((_) async {});
    when(() => store.remove(any())).thenAnswer((_) async {});
  });

  ProviderContainer makeContainer() {
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('defaults to null (follow device) when nothing is persisted', () {
    when(() => store.getString(PrefKeys.localeCode)).thenReturn(null);
    final container = makeContainer();

    expect(container.read(localeControllerProvider), isNull);
  });

  test('restores the persisted locale on build', () {
    when(() => store.getString(PrefKeys.localeCode)).thenReturn('ms');
    final container = makeContainer();

    expect(container.read(localeControllerProvider), const Locale('ms'));
  });

  test('setLocale() updates state and persists the choice', () async {
    when(() => store.getString(PrefKeys.localeCode)).thenReturn(null);
    final container = makeContainer();

    await container
        .read(localeControllerProvider.notifier)
        .setLocale(const Locale('zh'));

    expect(container.read(localeControllerProvider), const Locale('zh'));
    verify(() => store.setString(PrefKeys.localeCode, 'zh')).called(1);
  });

  test('setLocale(null) clears the persisted choice', () async {
    when(() => store.getString(PrefKeys.localeCode)).thenReturn('zh');
    final container = makeContainer();

    await container.read(localeControllerProvider.notifier).setLocale(null);

    expect(container.read(localeControllerProvider), isNull);
    verify(() => store.remove(PrefKeys.localeCode)).called(1);
  });
}
