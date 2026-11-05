// Guard: detect .dart files under lib/ that are unreachable from the app's
// entry points (dead files) via import/export/part traversal.
//
// The analyzer already flags in-library unused code (unused_import,
// unused_element, dead_code) but cannot detect a whole file that no other
// file ever imports — that's the gap this script fills. A file is "dead" if
// it cannot be reached by following import/export/part edges outward from
// the app's entry points (main*.dart, bootstrap.dart).
//
// Report-only (never deletes anything) — a candidate must still be manually
// verified (including a grep of test/, which this tool does not scan) before
// it's removed. Deleting a file can also orphan another file that only it
// used, so re-run after each deletion batch.
//
// Usage:
//   dart run tool/find_unused_dart.dart            # report-only, exit 0
//   dart run tool/find_unused_dart.dart --strict    # exit 1 if any found (CI)
import 'dart:io';

const _packageName = 'flutter_bedrock';

/// Entry-point roots the reachability graph is built from. Everything the
/// app can actually run reaches back to one of these.
const _roots = <String>{
  'lib/main.dart',
  'lib/main_dev.dart',
  'lib/main_staging.dart',
  'lib/main_prod.dart',
  'lib/bootstrap.dart',
};

/// Files intentionally unreferenced by import/export/part — never flag.
const _allowList = <String>{};

/// Directory prefixes that are intentionally unreferenced.
const _allowDirPrefixes = <String>[
  // Copy-to-scaffold feature template — never imported by the live app.
  'lib/features/_template/',
];

final _directiveRe = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

bool _isGenerated(String relative) {
  return relative.endsWith('.g.dart') ||
      relative.endsWith('.freezed.dart') ||
      relative.endsWith('.gen.dart') ||
      relative.contains('/l10n/generated/');
}

bool _isAllowListed(String relative) {
  if (_allowList.contains(relative)) return true;
  return _allowDirPrefixes.any(relative.startsWith);
}

/// Resolves a directive's URI (relative, or `package:flutter_bedrock/...`) to a
/// normalized `lib/...` path. Returns null for external packages / `dart:`.
String? _resolve(String fromFile, String uri) {
  if (uri.startsWith('package:$_packageName/')) {
    return 'lib/${uri.substring('package:$_packageName/'.length)}';
  }
  if (uri.startsWith('package:') || uri.startsWith('dart:')) return null;

  final fromDir = fromFile.contains('/')
      ? fromFile.substring(0, fromFile.lastIndexOf('/'))
      : '';
  final segments = [...fromDir.split('/'), ...uri.split('/')];
  final resolved = <String>[];
  for (final seg in segments) {
    if (seg.isEmpty || seg == '.') continue;
    if (seg == '..') {
      if (resolved.isNotEmpty) resolved.removeLast();
    } else {
      resolved.add(seg);
    }
  }
  return resolved.join('/');
}

void main(List<String> args) {
  final strict = args.contains('--strict');

  final libDir = Directory('lib');
  if (!libDir.existsSync()) {
    stderr.writeln(
      'tool/find_unused_dart.dart must run from the package root.',
    );
    exit(2);
  }

  // Non-generated .dart files under lib/ — the candidate universe.
  final allFiles = <String>{};
  // Every file, generated included: generated files still act as edge
  // *sources* so a part file's own imports keep reachability correct.
  final edgeSourceFiles = <String>{};

  for (final entity in libDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final relative = entity.path.replaceAll(r'\', '/');
    edgeSourceFiles.add(relative);
    if (!_isGenerated(relative)) allFiles.add(relative);
  }

  // Build adjacency: file -> set of files it imports/exports/parts.
  final graph = <String, Set<String>>{};
  for (final file in edgeSourceFiles) {
    final content = File(file).readAsStringSync();
    final edges = <String>{};
    for (final match in _directiveRe.allMatches(content)) {
      final resolved = _resolve(file, match.group(1)!);
      if (resolved != null) edges.add(resolved);
    }
    graph[file] = edges;
  }

  // Reachability traversal from the roots (order doesn't matter, so a
  // stack-based walk is used).
  final visited = <String>{};
  final stack = <String>[..._roots];
  while (stack.isNotEmpty) {
    final current = stack.removeLast();
    if (!visited.add(current)) continue;
    for (final next in graph[current] ?? const <String>{}) {
      if (!visited.contains(next)) stack.add(next);
    }
  }

  final candidates =
      allFiles
          .where((f) => !visited.contains(f))
          .where((f) => !_roots.contains(f))
          .where((f) => !_isAllowListed(f))
          .toList()
        ..sort();

  if (candidates.isEmpty) {
    stdout.writeln('✓ No unreachable .dart files found under lib/.');
    exit(0);
  }

  stdout
    ..writeln(
      '⚠ ${candidates.length} file(s) unreachable from the app entry '
      'points (candidates only — verify with a grep of lib/ and test/ '
      'before deleting):',
    )
    ..writeln();
  for (final c in candidates) {
    stdout.writeln('    $c');
  }

  if (strict) exit(1);
  exit(0);
}
