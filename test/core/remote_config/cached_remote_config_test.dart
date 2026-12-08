import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';
import '../../support/remote_config_fakes.dart';

const _flag = ConfigKey<bool>('flag', false);
const _label = ConfigKey<String>('label', 'default');
const _ratio = ConfigKey<double>('ratio', 0.5);

void main() {
  test('the defaults config is off and returns defaults', () async {
    const config = DefaultsRemoteConfig();
    expect(config.isEnabled, isFalse);
    expect(config.value(_flag), isFalse);
    await config.start();
    await config.onResume();
    await config.refresh(force: true);
    expect(await config.changes.isEmpty, isTrue);
  });

  test('cached values apply before any fetch', () async {
    final store = await storeWithConfig({'flag': true, 'label': 'cached'});
    final source = FakeConfigSource();
    final config = CachedRemoteConfig(
      store: store,
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    expect(config.value(_flag), isTrue);
    expect(config.value(_label), 'cached');
    expect(source.calls, 0);
  });

  test(
    'a fetch replaces the cache whole and announces changed names',
    () async {
      final store = await storeWithConfig({'flag': true, 'label': 'cached'});
      final source = FakeConfigSource()..next = {'flag': true, 'ratio': 2};
      final config = CachedRemoteConfig(
        store: store,
        logger: quietLogger(),
        source: source,
        now: () => DateTime.utc(2026, 12, 8),
      );
      addTearDown(config.dispose);
      final changes = <Set<String>>[];
      config.changes.listen(changes.add);

      await config.start();
      await Future<void>.delayed(Duration.zero);

      expect(config.value(_flag), isTrue);
      expect(config.value(_label), 'default');
      expect(config.value(_ratio), 2.0);
      expect(changes, [
        {'label', 'ratio'},
      ]);
      expect(
        jsonDecode(store.getString(PrefKeys.remoteConfigValues)!),
        {'flag': true, 'ratio': 2},
      );
      expect(
        store.getString(PrefKeys.remoteConfigFetchedAt),
        '2026-12-08T00:00:00.000Z',
      );
    },
  );

  test('values that are not String, num or bool are not kept', () async {
    final store = await storeWithConfig();
    final source = FakeConfigSource()
      ..next = {
        'label': ['a'],
        'flag': true,
      };
    final config = CachedRemoteConfig(
      store: store,
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    await config.start();
    expect(config.value(_label), 'default');
    expect(config.value(_flag), isTrue);
  });

  test('a wrong type reads the default and warns once per fetch', () async {
    final store = await storeWithConfig({'flag': 'yes'});
    final logger = quietLogger();
    final config = CachedRemoteConfig(store: store, logger: logger);
    addTearDown(config.dispose);
    expect(config.value(_flag), isFalse);
    expect(config.value(_flag), isFalse);
    expect(
      RegExp('Remote config flag').allMatches(logText(logger)),
      hasLength(1),
    );
  });

  test(
    'a failed fetch keeps the cache and retries on the next resume',
    () async {
      var now = DateTime.utc(2026, 12, 8, 9);
      final store = await storeWithConfig({'flag': true});
      final logger = quietLogger();
      final source = FakeConfigSource()..error = StateError('down');
      final config = CachedRemoteConfig(
        store: store,
        logger: logger,
        source: source,
        now: () => now,
      );
      addTearDown(config.dispose);
      await config.start();
      expect(config.value(_flag), isTrue);
      expect(logText(logger), contains('Remote config fetch failed'));
      expect(logText(logger), isNot(contains('down')));

      source.error = null;
      now = now.add(const Duration(minutes: 1));
      await config.onResume();
      expect(source.calls, 2);
    },
  );

  test(
    'resume fetches only after the refresh interval; force always',
    () async {
      var now = DateTime.utc(2026, 12, 8, 9);
      final source = FakeConfigSource();
      final config = CachedRemoteConfig(
        store: await storeWithConfig(),
        logger: quietLogger(),
        source: source,
        now: () => now,
      );
      addTearDown(config.dispose);
      await config.start();
      expect(source.calls, 1);

      now = now.add(const Duration(hours: 11));
      await config.onResume();
      expect(source.calls, 1);

      now = now.add(const Duration(hours: 1));
      await config.onResume();
      expect(source.calls, 2);

      await config.refresh(force: true);
      expect(source.calls, 3);
    },
  );

  test('start always fetches, even within the interval', () async {
    final store = await storeWithConfig();
    await store.setString(
      PrefKeys.remoteConfigFetchedAt,
      DateTime.now().toUtc().toIso8601String(),
    );
    final source = FakeConfigSource();
    final config = CachedRemoteConfig(
      store: store,
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    await config.start();
    expect(source.calls, 1);
  });

  test('a result from an older fetch is dropped', () async {
    final source = QueuedConfigSource();
    final config = CachedRemoteConfig(
      store: await storeWithConfig(),
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    final first = config.refresh(force: true);
    final second = config.refresh(force: true);
    source.complete(1, {'label': 'new'});
    await second;
    source.complete(0, {'label': 'old'});
    await first;
    expect(config.value(_label), 'new');
  });

  test('without a source nothing is fetched', () async {
    final store = await storeWithConfig({'label': 'cached'});
    final config = CachedRemoteConfig(store: store, logger: quietLogger());
    addTearDown(config.dispose);
    await config.start();
    await config.refresh(force: true);
    expect(config.value(_label), 'cached');
    expect(store.getString(PrefKeys.remoteConfigFetchedAt), isNull);
  });

  test('an unreadable cache is ignored with a warning', () async {
    final store = await storeWithConfig();
    await store.setString(PrefKeys.remoteConfigValues, '{not json');
    final logger = quietLogger();
    final config = CachedRemoteConfig(store: store, logger: logger);
    addTearDown(config.dispose);
    expect(config.value(_label), 'default');
    expect(logText(logger), contains('unreadable remote config cache'));
  });

  test('a fetch that never answers times out after 10 seconds', () async {
    final store = await storeWithConfig({'flag': true});
    final logger = quietLogger();
    fakeAsync((async) {
      final config = CachedRemoteConfig(
        store: store,
        logger: logger,
        source: HangingConfigSource(),
      );
      var done = false;
      unawaited(config.start().then((_) => done = true));
      async.elapse(const Duration(seconds: 9));
      expect(done, isFalse);
      async.elapse(const Duration(seconds: 1));
      expect(done, isTrue);
      expect(config.value(_flag), isTrue);
      expect(logText(logger), contains('Remote config fetch failed'));
      unawaited(config.dispose());
      async.flushMicrotasks();
    });
  });
}
