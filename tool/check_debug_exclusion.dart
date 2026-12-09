import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Proves the debug drawer is (or is not) compiled into a release binary.
///
///   dart run tool/check_debug_exclusion.dart `<file>` --expect absent|present
///
/// `<file>` is an APK (Android stores lib/*/libapp.so uncompressed, so its
/// bytes are searched as they are) or a raw binary such as iOS
/// Runner.app/Frameworks/App.framework/App. The marker is read from
/// lib/debug/debug_tools.dart. Exit 0: as expected; 1: not; 64: usage.
/// CI runs `absent` on prod builds and `present` on the staging build, the
/// positive control that proves the search can see the marker
/// (docs/debug-drawer.md#production-exclusion).
Future<void> main(List<String> args) async {
  exitCode = await runCheck(args);
}

Future<int> runCheck(
  List<String> args, {
  StringSink? out,
  StringSink? err,
  String markerSourcePath = 'lib/debug/debug_tools.dart',
}) async {
  final stdoutSink = out ?? stdout;
  final stderrSink = err ?? stderr;
  const usage =
      'Usage: dart run tool/check_debug_exclusion.dart <file> '
      '--expect absent|present';
  if (args.length != 3 || args[1] != '--expect') {
    stderrSink.writeln(usage);
    return 64;
  }
  final expectPresent = switch (args[2]) {
    'present' => true,
    'absent' => false,
    _ => null,
  };
  if (expectPresent == null) {
    stderrSink.writeln(usage);
    return 64;
  }
  final file = File(args[0]);
  if (!file.existsSync()) {
    stderrSink.writeln('No such file: ${args[0]}');
    return 64;
  }
  final String marker;
  try {
    marker = readMarker(File(markerSourcePath).readAsStringSync());
  } on Object catch (error) {
    stderrSink.writeln('Cannot read the marker from $markerSourcePath: $error');
    return 64;
  }
  final found = containsMarker(await file.readAsBytes(), marker);
  if (found == expectPresent) {
    stdoutSink.writeln(
      'OK: the debug drawer marker is ${found ? 'present in' : 'absent from'} '
      '${args[0]}.',
    );
    return 0;
  }
  stderrSink.writeln(
    found
        ? 'FAIL: ${args[0]} contains the debug drawer (marker "$marker"). '
              'A reference to lib/debug/ escaped the debugToolsAvailable '
              'guard (docs/debug-drawer.md#production-exclusion).'
        : 'FAIL: ${args[0]} does not contain the marker "$marker", so this '
              'check cannot see the drawer. Has the binary format changed '
              '(compressed native libraries, obfuscated strings)?',
  );
  return 1;
}

/// The marker's value from `debug_tools.dart` source.
String readMarker(String debugToolsSource) {
  final match = RegExp(
    r'''debugToolsMarker\s*=\s*'([^']+)';''',
  ).firstMatch(debugToolsSource);
  if (match == null) {
    throw const FormatException('debugToolsMarker declaration not found');
  }
  return match.group(1)!;
}

/// Whether [bytes] contain [marker] as Latin-1 or UTF-16LE (the two forms a
/// Dart AOT snapshot stores string literals in).
bool containsMarker(Uint8List bytes, String marker) => [
  latin1.encode(marker),
  [
    for (final unit in marker.codeUnits) ...[unit & 0xff, unit >> 8],
  ],
].any((needle) => _indexOf(bytes, needle) >= 0);

int _indexOf(Uint8List haystack, List<int> needle) {
  if (needle.isEmpty) return 0;
  final first = needle.first;
  final last = haystack.length - needle.length;
  var i = 0;
  while (i <= last) {
    i = haystack.indexOf(first, i);
    if (i < 0 || i > last) return -1;
    var j = 1;
    while (j < needle.length && haystack[i + j] == needle[j]) {
      j++;
    }
    if (j == needle.length) return i;
    i++;
  }
  return -1;
}
