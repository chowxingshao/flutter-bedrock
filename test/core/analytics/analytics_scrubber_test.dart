import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_scrubber.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('names', () {
    for (final name in ['item_created', 'a', 'x${'1' * 39}']) {
      test('"$name" is valid', () {
        expect(AnalyticsScrubber.isValidName(name), isTrue);
      });
    }
    for (final name in [
      '',
      'Item_created',
      '1st',
      '_x',
      'item-created',
      'x${'1' * 40}',
      'firebase_x',
      'google_x',
      'ga_x',
    ]) {
      test('"$name" is invalid', () {
        expect(AnalyticsScrubber.isValidName(name), isFalse);
      });
    }
  });

  group('rejection', () {
    test('a bad event name rejects the event', () {
      final result = AnalyticsScrubber.scrub(const AnalyticsEvent('Bad'));
      expect(result.event, isNull);
      expect(result.rejected, contains('?ad'));
    });

    test('an over-long name is cut to 40 characters in the message', () {
      final result = AnalyticsScrubber.scrub(AnalyticsEvent('A' * 60));
      expect(result.rejected, contains('"${'?' * 40}"'));
    });

    test('a bad param key rejects the event', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {'Bad-Key': 1}),
      );
      expect(result.event, isNull);
      expect(result.rejected, contains('?ad??ey'));
    });

    test('more than 25 params rejects the event', () {
      final result = AnalyticsScrubber.scrub(
        AnalyticsEvent('ok', {for (var i = 0; i < 26; i++) 'p$i': i}),
      );
      expect(result.event, isNull);
    });

    test('a non-primitive value rejects the event', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {
          'tags': <String>['a'],
        }),
      );
      expect(result.event, isNull);
      expect(result.rejected, contains('tags'));
    });
  });

  group('personal data', () {
    test('personal-looking keys are dropped; others survive', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {
          'email': 'x',
          'user_email': 'x',
          'phone_number': 'x',
          'mobile': 'x',
          'display_name': 'x',
          'home_address': 'x',
          'birth_year': 1990,
          'dob': 'x',
          'nric': 'x',
          'ic': 'x',
          'passport': 'x',
          'ssn': 'x',
          'postcode': 'x',
          'icon': 'star',
          'topic': 'news',
          'count': 2,
        }),
      );
      expect(result.event!.params, {
        'icon': 'star',
        'topic': 'news',
        'count': 2,
      });
      expect(result.changedKeys, hasLength(13));
    });

    test('email- and phone-looking values are replaced', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {
          'contact': 'write to a.b@example.com please',
          'caller': '+60 12-345 6789',
          'day': '2026-12-08',
          'code': 'ABC-123',
        }),
      );
      expect(result.event!.params['contact'], '[REDACTED]');
      expect(result.event!.params['caller'], '[REDACTED]');
      expect(result.event!.params['day'], '2026-12-08');
      expect(result.event!.params['code'], 'ABC-123');
      expect(result.changedKeys, unorderedEquals(['contact', 'caller']));
    });

    test('secrets are redacted with Redactor', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {'detail': 'Bearer abc.def.ghi'}),
      );
      expect(result.event!.params['detail'], isNot(contains('abc.def.ghi')));
      expect(result.changedKeys, ['detail']);
    });

    test('strings are capped at 100 characters', () {
      final result = AnalyticsScrubber.scrub(
        AnalyticsEvent('ok', {'text': 'a' * 150}),
      );
      expect(result.event!.params['text'], 'a' * 100);
      expect(result.changedKeys, isEmpty);
    });

    test('numbers and bools pass unchanged', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {'n': 123456789012, 'b': true}),
      );
      expect(result.event!.params, {'n': 123456789012, 'b': true});
    });
  });
}
