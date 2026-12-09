import 'package:flutter/services.dart' show appFlavor;

/// True in dev and staging builds, false in prod. `appFlavor` is a
/// compile-time constant (`--flavor`), so code behind `if
/// (debugToolsAvailable)` is removed from prod builds entirely
/// (docs/debug-drawer.md).
const bool debugToolsAvailable = appFlavor != 'prod';

/// Compiled into a binary only together with the drawer.
/// `tool/check_debug_exclusion.dart` searches release binaries for it: CI
/// fails if a prod binary contains it, or a staging binary does not.
const String debugToolsMarker = 'bedrock-debug-drawer-7f3a9c2e';

/// Preference keys owned by the debug drawer.
abstract final class DebugPrefKeys {
  /// `mock` or `remote`: the API mode the next launch uses. Absent: follow
  /// the env file.
  static const apiMode = 'flutter_bedrock.debug.api_mode';

  /// Where the bug button rests: `<start|end>:<fraction of height>`.
  static const buttonPosition = 'flutter_bedrock.debug.button_position';
}
