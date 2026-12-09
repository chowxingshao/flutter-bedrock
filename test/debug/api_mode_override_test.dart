import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/debug/api_mode_override.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _file = {
  'API_MODE': 'mock',
  'API_BASE_URL': 'https://mock.bedrock.invalid',
  'ENABLE_AUTH': 'false',
  'REMOTE_API_BASE_URL': 'https://api.example.com',
};

void main() {
  test('reads only mock and remote', () {
    expect(readApiModeOverride('mock'), ApiMode.mock);
    expect(readApiModeOverride('remote'), ApiMode.remote);
    expect(readApiModeOverride(null), isNull);
    expect(readApiModeOverride('prod'), isNull);
  });

  test('the env file mode follows Env.fromMap defaults', () {
    expect(envFileApiMode(Flavor.dev, const {}), ApiMode.mock);
    expect(envFileApiMode(Flavor.staging, const {}), ApiMode.mock);
    expect(envFileApiMode(Flavor.prod, const {}), ApiMode.remote);
    expect(
      envFileApiMode(Flavor.dev, const {'API_MODE': 'remote'}),
      ApiMode.remote,
    );
    expect(
      envFileApiMode(Flavor.prod, const {'API_MODE': 'mock'}),
      ApiMode.mock,
    );
  });

  test('remote points API_BASE_URL at REMOTE_API_BASE_URL', () {
    expect(apiModeOverrides(ApiMode.remote, _file), {
      'API_MODE': 'remote',
      'API_BASE_URL': 'https://api.example.com',
    });
    expect(apiModeOverrides(ApiMode.mock, _file), {'API_MODE': 'mock'});
  });

  test('refuses remote without REMOTE_API_BASE_URL', () {
    expect(
      apiModeRefusal(Flavor.dev, {
        ..._file,
        'REMOTE_API_BASE_URL': ' ',
      }, ApiMode.remote),
      'Set REMOTE_API_BASE_URL in .env.dev.',
    );
  });

  test('refuses what Env refuses, e.g. remote with demo auth on', () {
    expect(
      apiModeRefusal(Flavor.dev, {
        ..._file,
        'ENABLE_AUTH': 'true',
      }, ApiMode.remote),
      contains('AuthRepository'),
    );
    expect(apiModeRefusal(Flavor.dev, _file, ApiMode.remote), isNull);
    expect(apiModeRefusal(Flavor.dev, _file, ApiMode.mock), isNull);
  });

  group('loadEnvForDebugBuild', () {
    Future<({Env env, String? discarded, List<Map<String, String>> loads})> run(
      Map<String, Object> prefsValues,
      Map<String, String> file,
    ) async {
      SharedPreferences.setMockInitialValues(prefsValues);
      final prefs = await SharedPreferences.getInstance();
      final loads = <Map<String, String>>[];
      final result = await loadEnvForDebugBuild(
        Flavor.dev,
        prefs: prefs,
        readFile: () async => file,
        load: (overrides) async {
          loads.add(overrides);
          return Env.fromMap(Flavor.dev, {...file, ...overrides});
        },
      );
      return (env: result.env, discarded: result.discarded, loads: loads);
    }

    test('no override loads the file values', () async {
      final r = await run({}, _file);
      expect(r.loads, [<String, String>{}]);
      expect(r.discarded, isNull);
      expect(r.env.apiMode, ApiMode.mock);
    });

    test('a valid override is applied', () async {
      final r = await run({DebugPrefKeys.apiMode: 'remote'}, _file);
      expect(r.env.apiMode, ApiMode.remote);
      expect(r.env.apiBaseUrl, 'https://api.example.com');
      expect(r.discarded, isNull);
    });

    test('an override that no longer validates is deleted', () async {
      final r = await run(
        {DebugPrefKeys.apiMode: 'remote'},
        {
          ..._file,
          'ENABLE_AUTH': 'true',
        },
      );
      expect(r.env.apiMode, ApiMode.mock);
      expect(r.discarded, contains('AuthRepository'));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(DebugPrefKeys.apiMode), isNull);
    });
  });
}
