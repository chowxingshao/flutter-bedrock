import 'package:flutter_bedrock/core/config/app_capabilities.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('development defaults to mocks with optional services disabled', () {
    final env = Env.fromMap(Flavor.dev, const {});
    expect(env.apiMode, ApiMode.mock);
    expect(env.capabilities.push, isFalse);
    expect(env.capabilities.database, isFalse);
    expect(env.capabilities.biometrics, isFalse);
  });
  test('production rejects demo transport', () {
    expect(
      () => Env.fromMap(Flavor.prod, const {'API_MODE': 'mock'}),
      throwsFormatException,
    );
  });
  test('production requires a valid remote URL', () {
    expect(() => Env.fromMap(Flavor.prod, const {}), throwsFormatException);
    expect(
      () => Env.fromMap(Flavor.prod, const {
        'API_BASE_URL': 'https://api.example.com',
      }),
      returnsNormally,
    );
  });
  test('invalid booleans are rejected rather than silently disabled', () {
    expect(
      () => Env.fromMap(Flavor.dev, const {'ENABLE_PUSH': 'tru'}),
      throwsFormatException,
    );
  });
  test('crash reporting is off by default and parsed strictly', () {
    expect(
      Env.fromMap(Flavor.dev, const {}).capabilities.crashReporting,
      isFalse,
    );
    expect(
      Env.fromMap(Flavor.dev, const {
        'ENABLE_CRASH_REPORTING': 'true',
      }).capabilities.crashReporting,
      isTrue,
    );
    expect(
      () => Env.fromMap(Flavor.dev, const {'ENABLE_CRASH_REPORTING': 'yes'}),
      throwsFormatException,
    );
  });

  test('app gates are on unless turned off', () {
    expect(Env.fromMap(Flavor.dev, const {}).capabilities.appGates, isTrue);
    expect(
      Env.fromMap(Flavor.dev, const {
        'ENABLE_APP_GATES': 'false',
      }).capabilities.appGates,
      isFalse,
    );
    expect(const AppCapabilities().appGates, isFalse);
  });

  test('store links are optional and must use a store scheme', () {
    final none = Env.fromMap(Flavor.dev, const {'STORE_URL_ANDROID': ''});
    expect(none.storeUrlAndroid, isNull);
    expect(none.storeUrlIos, isNull);
    final set = Env.fromMap(Flavor.dev, const {
      'STORE_URL_ANDROID': 'market://details?id=com.example',
      'STORE_URL_IOS': 'https://apps.apple.com/app/id123',
    });
    expect(set.storeUrlAndroid, Uri.parse('market://details?id=com.example'));
    expect(set.storeUrlIos, Uri.parse('https://apps.apple.com/app/id123'));
    for (final bad in ['http://example.com', 'not a url', 'javascript:x']) {
      expect(
        () => Env.fromMap(Flavor.dev, {'STORE_URL_IOS': bad}),
        throwsFormatException,
        reason: bad,
      );
    }
  });

  test('the reachability check is on unless turned off', () {
    expect(
      Env.fromMap(Flavor.dev, const {}).capabilities.reachabilityCheck,
      isTrue,
    );
    expect(
      Env.fromMap(Flavor.dev, const {
        'ENABLE_REACHABILITY_CHECK': 'false',
      }).capabilities.reachabilityCheck,
      isFalse,
    );
    expect(const AppCapabilities().reachabilityCheck, isFalse);
  });

  test('the health-check path defaults to / and must be a path', () {
    expect(Env.fromMap(Flavor.dev, const {}).healthCheckPath, '/');
    expect(
      Env.fromMap(Flavor.dev, const {'HEALTH_CHECK_PATH': ''}).healthCheckPath,
      '/',
    );
    expect(
      Env.fromMap(Flavor.dev, const {
        'HEALTH_CHECK_PATH': ' /health ',
      }).healthCheckPath,
      '/health',
    );
    for (final bad in ['health', 'https://x.example/health', '//x']) {
      expect(
        () => Env.fromMap(Flavor.dev, {'HEALTH_CHECK_PATH': bad}),
        throwsFormatException,
        reason: bad,
      );
    }
  });

  group('product services', () {
    test('are off by default with documented tuning defaults', () {
      final env = Env.fromMap(Flavor.dev, const {});
      expect(env.capabilities.analytics, isFalse);
      expect(env.capabilities.remoteConfig, isFalse);
      expect(env.capabilities.inAppReview, isFalse);
      expect(env.analyticsConsentDefault, isFalse);
      expect(env.remoteConfigRefreshInterval, const Duration(minutes: 720));
      expect(env.reviewMinDays, 3);
      expect(env.reviewMinEvents, 3);
      expect(env.reviewCooldownDays, 90);
    });

    test('flags and tuning keys are read', () {
      final env = Env.fromMap(Flavor.dev, const {
        'ENABLE_ANALYTICS': 'true',
        'ENABLE_REMOTE_CONFIG': 'true',
        'ENABLE_IN_APP_REVIEW': 'true',
        'ANALYTICS_CONSENT_DEFAULT': 'true',
        'REMOTE_CONFIG_REFRESH_MINUTES': '30',
        'REVIEW_MIN_DAYS': '0',
        'REVIEW_MIN_EVENTS': '1',
        'REVIEW_COOLDOWN_DAYS': '7',
      });
      expect(env.capabilities.analytics, isTrue);
      expect(env.capabilities.remoteConfig, isTrue);
      expect(env.capabilities.inAppReview, isTrue);
      expect(env.analyticsConsentDefault, isTrue);
      expect(env.remoteConfigRefreshInterval, const Duration(minutes: 30));
      expect(env.reviewMinDays, 0);
      expect(env.reviewMinEvents, 1);
      expect(env.reviewCooldownDays, 7);
    });

    for (final (key, value) in [
      ('ENABLE_ANALYTICS', 'yes'),
      ('ANALYTICS_CONSENT_DEFAULT', 'maybe'),
      ('REMOTE_CONFIG_REFRESH_MINUTES', '0'),
      ('REMOTE_CONFIG_REFRESH_MINUTES', 'soon'),
      ('REVIEW_MIN_DAYS', '-1'),
      ('REVIEW_MIN_EVENTS', '0'),
      ('REVIEW_COOLDOWN_DAYS', '0'),
      ('REVIEW_COOLDOWN_DAYS', '1.5'),
    ]) {
      test('$key=$value is rejected', () {
        expect(
          () => Env.fromMap(Flavor.dev, {key: value}),
          throwsFormatException,
        );
      });
    }

    test('a blank tuning value means the default', () {
      final env = Env.fromMap(Flavor.dev, const {'REVIEW_MIN_DAYS': ' '});
      expect(env.reviewMinDays, 3);
    });
  });

  group('opt-in security', () {
    const p1 = 'hDNM8RXZ7xilMRfAZ34r1/WxY2uzAifxPUdrARDnEoc=';
    const p2 = 'r2H+ZgB7eC4qvLPOCJe1Mi5pHS6jFkrmTm3Az9wK4Jw=';
    Map<String, String> remote(Map<String, String> extra) => {
      'API_MODE': 'remote',
      'API_BASE_URL': 'https://api.example.com/v1',
      ...extra,
    };

    test('both flags are off by default and pins are not parsed', () {
      final env = Env.fromMap(Flavor.dev, const {
        'CERT_PINS': 'junk',
        'CERT_PINS_EXPIRE': 'junk',
      });
      expect(env.capabilities.privacyScreen, isFalse);
      expect(env.capabilities.certPinning, isFalse);
      expect(env.certPins, isNull);
    });

    test('ENABLE_PRIVACY_SCREEN is parsed strictly', () {
      expect(
        Env.fromMap(Flavor.dev, const {
          'ENABLE_PRIVACY_SCREEN': 'true',
        }).capabilities.privacyScreen,
        isTrue,
      );
      expect(
        () => Env.fromMap(Flavor.dev, const {'ENABLE_PRIVACY_SCREEN': 'yes'}),
        throwsFormatException,
      );
    });

    test('pinning on exposes the parsed pins', () {
      final env = Env.fromMap(
        Flavor.staging,
        remote({
          'ENABLE_CERT_PINNING': 'true',
          'CERT_PINS': 'api.example.com:$p1,$p2',
          'CERT_PINS_EXPIRE': '2027-06-30',
        }),
      );
      expect(env.capabilities.certPinning, isTrue);
      expect(env.certPins!.pinsFor('api.example.com'), {p1, p2});
      expect(env.certPins!.expiresOn, DateTime.utc(2027, 6, 30));
    });

    test('pinning on rejects bad pins', () {
      expect(
        () => Env.fromMap(
          Flavor.staging,
          remote({
            'ENABLE_CERT_PINNING': 'true',
            'CERT_PINS': 'api.example.com:$p1',
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => Env.fromMap(
          Flavor.staging,
          remote({'ENABLE_CERT_PINNING': 'true'}),
        ),
        throwsFormatException,
      );
    });

    test('remote mode requires the API host to be pinned', () {
      expect(
        () => Env.fromMap(
          Flavor.staging,
          remote({
            'ENABLE_CERT_PINNING': 'true',
            'CERT_PINS': 'cdn.example.com:$p1,$p2',
          }),
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('api.example.com'),
          ),
        ),
      );
    });

    test('remote mode rejects an http API URL while pinning is on', () {
      expect(
        () => Env.fromMap(Flavor.staging, {
          'API_MODE': 'remote',
          'API_BASE_URL': 'http://api.example.com/v1',
          'ENABLE_CERT_PINNING': 'true',
          'CERT_PINS': 'api.example.com:$p1,$p2',
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('HTTPS'),
          ),
        ),
      );
    });

    test('mock mode does not require the API host to be pinned', () {
      final env = Env.fromMap(Flavor.dev, {
        'ENABLE_CERT_PINNING': 'true',
        'CERT_PINS': 'cdn.example.com:$p1,$p2',
      });
      expect(env.certPins!.pinsFor('cdn.example.com'), isNotNull);
    });

    test('pinning on rejects a bad expiry date', () {
      expect(
        () => Env.fromMap(
          Flavor.staging,
          remote({
            'ENABLE_CERT_PINNING': 'true',
            'CERT_PINS': 'api.example.com:$p1,$p2',
            'CERT_PINS_EXPIRE': '2027-13-01',
          }),
        ),
        throwsFormatException,
      );
    });
  });
}
