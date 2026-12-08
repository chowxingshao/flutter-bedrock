import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/analytics_fakes.dart';

Future<void> _flush() => Future<void>.delayed(Duration.zero);

class _ThrowingStore extends KeyValueStore {
  // The base field is private, so a super parameter cannot be named.
  // ignore: use_super_parameters
  _ThrowingStore(SharedPreferences prefs) : super(prefs);

  @override
  Future<void> setBool(String key, {required bool value}) =>
      throw StateError('disk full');
}

void main() {
  late KeyValueStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.create();
  });

  SinkAnalyticsService service(
    List<RecordingAnalyticsSink> sinks, {
    bool consentDefault = true,
  }) => SinkAnalyticsService(
    sinks: sinks,
    store: store,
    logger: quietLogger(),
    consentDefault: consentDefault,
  );

  test('the disabled service is off and does nothing', () async {
    const disabled = DisabledAnalyticsService();
    expect(disabled.isEnabled, isFalse);
    expect(disabled.consented, isFalse);
    disabled
      ..log(const AnalyticsEvent('x'))
      ..screenView('/home')
      ..setUserId('1');
    await disabled.setConsent(value: true);
    expect(disabled.consented, isFalse);
  });

  test('with consent, a valid event reaches every sink scrubbed', () async {
    final a = RecordingAnalyticsSink();
    final b = RecordingAnalyticsSink();
    service([a, b]).log(
      const AnalyticsEvent('item_created', {'status': 'active', 'email': 'x'}),
    );
    await _flush();
    expect(a.calls, [
      'collection true',
      'event item_created {status: active}',
    ]);
    expect(b.calls, a.calls);
  });

  test('a rejected event reaches no sink and is logged', () async {
    final sink = RecordingAnalyticsSink();
    final logger = quietLogger();
    SinkAnalyticsService(
      sinks: [sink],
      store: store,
      logger: logger,
      consentDefault: true,
    ).log(const AnalyticsEvent('Bad Name'));
    await _flush();
    expect(sink.calls, ['collection true']);
    expect(logText(logger), contains('Analytics event dropped'));
  });

  test('a scrubbed key is named in a warning without its value', () async {
    final logger = quietLogger();
    SinkAnalyticsService(
      sinks: [RecordingAnalyticsSink()],
      store: store,
      logger: logger,
      consentDefault: true,
    ).log(const AnalyticsEvent('ok', {'email': 'a.b@example.com'}));
    await _flush();
    final text = logText(logger);
    expect(text, contains('email'));
    expect(text, isNot(contains('a.b@example.com')));
  });

  test('consent defaults from env and tells sinks once when off', () async {
    final sink = RecordingAnalyticsSink();
    final analytics = service([sink], consentDefault: false);
    await _flush();
    expect(analytics.consented, isFalse);
    expect(sink.calls, ['collection false']);
    analytics
      ..log(const AnalyticsEvent('x'))
      ..screenView('/home');
    await _flush();
    expect(sink.calls, ['collection false']);
  });

  test('consent default true tells sinks exactly once at startup', () async {
    final sink = RecordingAnalyticsSink();
    service([sink]);
    await _flush();
    expect(sink.calls, ['collection true']);
  });

  test('stored consent wins over the env default', () async {
    await store.setBool(PrefKeys.analyticsConsent, value: false);
    expect(service([RecordingAnalyticsSink()]).consented, isFalse);
  });

  test('setConsent persists and tells sinks only on a change', () async {
    final sink = RecordingAnalyticsSink();
    final analytics = service([sink]);
    await _flush();
    sink.calls.clear();
    await analytics.setConsent(value: true);
    await _flush();
    expect(sink.calls, isEmpty);
    expect(store.getBool(PrefKeys.analyticsConsent), isTrue);

    await analytics.setConsent(value: false);
    await _flush();
    expect(sink.calls, ['collection false']);
    expect(store.getBool(PrefKeys.analyticsConsent), isFalse);
  });

  test('the user id is forwarded only with consent', () async {
    final sink = RecordingAnalyticsSink();
    final analytics = service([sink], consentDefault: false);
    await _flush();
    sink.calls.clear();

    analytics.setUserId('u1');
    await _flush();
    expect(sink.calls, isEmpty);

    await analytics.setConsent(value: true);
    await _flush();
    expect(sink.calls, ['collection true', 'user u1']);

    analytics
      ..setUserId('u1')
      ..setUserId(null);
    await _flush();
    expect(sink.calls, ['collection true', 'user u1', 'user null']);
  });

  test(
    'a sign-out while consent is off is re-sent on the next grant',
    () async {
      final sink = RecordingAnalyticsSink();
      final analytics = service([sink]);
      await _flush();
      sink.calls.clear();

      analytics.setUserId('u1');
      await analytics.setConsent(value: false);
      analytics.setUserId(null);
      await analytics.setConsent(value: true);
      await _flush();

      expect(sink.calls, [
        'user u1',
        'collection false',
        'collection true',
        'user null',
      ]);
    },
  );

  test('a failing store write still flips consent and tells sinks', () async {
    final sink = RecordingAnalyticsSink();
    final logger = quietLogger();
    final analytics = SinkAnalyticsService(
      sinks: [sink],
      store: _ThrowingStore(await SharedPreferences.getInstance()),
      logger: logger,
      consentDefault: true,
    );
    await _flush();
    sink.calls.clear();
    await analytics.setConsent(value: false);
    await _flush();
    expect(analytics.consented, isFalse);
    expect(sink.calls, ['collection false']);
    expect(logText(logger), contains('Could not store analytics consent'));
  });

  test('screen views pass the pattern; empty patterns are ignored', () async {
    final sink = RecordingAnalyticsSink();
    service([sink])
      ..screenView('/items/:id')
      ..screenView('');
    await _flush();
    expect(sink.calls, ['collection true', 'screen /items/:id']);
  });

  test('a throwing sink is logged once and does not stop others', () async {
    final good = RecordingAnalyticsSink();
    final bad = ThrowingAnalyticsSink();
    final logger = quietLogger();
    SinkAnalyticsService(
        sinks: [bad, good],
        store: store,
        logger: logger,
        consentDefault: true,
      )
      ..log(const AnalyticsEvent('a'))
      ..log(const AnalyticsEvent('b'));
    await _flush();
    expect(bad.calls, 3);
    expect(good.calls, ['collection true', 'event a {}', 'event b {}']);
    expect(
      RegExp('Analytics sink').allMatches(logText(logger)),
      hasLength(1),
    );
  });
}
