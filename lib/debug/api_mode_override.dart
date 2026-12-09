import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The stored override, or `null` for "follow the env file".
ApiMode? readApiModeOverride(String? stored) => switch (stored) {
  'mock' => ApiMode.mock,
  'remote' => ApiMode.remote,
  _ => null,
};

/// The mode the env file selects: `API_MODE` when set, else the `Env.fromMap`
/// default (prod remote, otherwise mock). This is what the next launch uses
/// when no override is stored.
ApiMode envFileApiMode(Flavor flavor, Map<String, String> fileValues) =>
    readApiModeOverride(fileValues['API_MODE']) ??
    (flavor.isProd ? ApiMode.remote : ApiMode.mock);

/// The env values [mode] replaces. Remote targets `REMOTE_API_BASE_URL`;
/// mock keeps the file's base URL (the mock adapter answers everything).
Map<String, String> apiModeOverrides(
  ApiMode mode,
  Map<String, String> fileValues,
) => switch (mode) {
  ApiMode.remote => {
    'API_MODE': 'remote',
    'API_BASE_URL': fileValues['REMOTE_API_BASE_URL']?.trim() ?? '',
  },
  ApiMode.mock => {'API_MODE': 'mock'},
};

/// Why [mode] cannot be used with these env values, or `null` if it can.
/// Runs the same validation as startup (`Env.fromMap`).
String? apiModeRefusal(
  Flavor flavor,
  Map<String, String> fileValues,
  ApiMode mode,
) {
  if (mode == ApiMode.remote &&
      (fileValues['REMOTE_API_BASE_URL']?.trim() ?? '').isEmpty) {
    return 'Set REMOTE_API_BASE_URL in ${flavor.envFileName}.';
  }
  try {
    Env.fromMap(flavor, {
      ...fileValues,
      ...apiModeOverrides(mode, fileValues),
    });
    return null;
  } on FormatException catch (error) {
    return error.message;
  }
}

/// Loads `Env` for a dev or staging launch with the stored API-mode
/// override. An override that no longer validates (the env file changed) is
/// deleted and the file values load instead, so it can never stop the app
/// starting; [discarded] then says why, for the caller to log once the
/// logger exists.
Future<({Env env, String? discarded})> loadEnvForDebugBuild(
  Flavor flavor, {
  required SharedPreferences prefs,
  required Future<Map<String, String>> Function() readFile,
  required Future<Env> Function(Map<String, String> overrides) load,
}) async {
  final mode = readApiModeOverride(prefs.getString(DebugPrefKeys.apiMode));
  if (mode == null) return (env: await load(const {}), discarded: null);
  final file = await readFile();
  final refusal = apiModeRefusal(flavor, file, mode);
  if (refusal == null) {
    return (env: await load(apiModeOverrides(mode, file)), discarded: null);
  }
  await prefs.remove(DebugPrefKeys.apiMode);
  return (env: await load(const {}), discarded: refusal);
}
