// Guard: enforce a single icon rendering path across the app.
//
// All icons must go through `AppIcon` (see
// lib/shared/widgets/app_icon/app_icon.dart) with a name from the `AppIcons`
// / `AppImages` semantic catalog (lib/shared/widgets/app_icon/app_icons.dart,
// app_images.dart). This script bans the alternatives so they can't creep
// back in:
//
//   * Material's `Icon(...)` widget and `Icons.*` glyphs;
//   * Font Awesome's `FaIcon(...)` widget and `FontAwesomeIcons.*` glyphs;
//   * Huge Icons' raw `HugeIcon(...)` widget (use `AppIcon` instead);
//   * a raw `HugeIcons.*` glyph anywhere outside the catalog itself (use
//     `AppIcons.*` — a glyph addressed by concept, not by which pack drew it).
//
// We can't express this as a `custom_lint` rule (the IDE-squiggle approach):
// `custom_lint_builder` requires `analyzer ^8`, but this project is pinned to
// `analyzer 9` by Flutter's `meta` and `riverpod_generator`. So this standalone
// script is wired into CI / pre-commit instead.
//
// Escape hatch (for the rare, deliberate exception — e.g. feeding Material
// `Icon`s to `Switch.thumbIcon` via `AppSwitch`, which Material requires):
//
//   * `// ignore: material_icons` on a line skips the guard for that line;
//   * `// ignore_for_file: material_icons` anywhere skips the whole file.
//
// Mirrors the analyzer's own `ignore` syntax. Use sparingly and only where a
// Flutter API genuinely demands a Material icon.
//
// Usage:
//   dart run tool/check_material_icons.dart
//
// Exits 0 when clean, 1 when any banned usage is found.
import 'dart:io';

/// A banned pattern paired with the guidance shown when it's hit.
class _Ban {
  const _Ban(this.pattern, this.hint);
  final RegExp pattern;
  final String hint;
}

/// Banned icon usages. `\b` before each widget name means `AppIcon(` is never
/// matched (no word boundary after the preceding letter).
final _bans = <_Ban>[
  // Material.
  _Ban(RegExp(r'\bIcon\('), "Material's Icon(...) widget"),
  _Ban(RegExp(r'\bIcons\.'), "Material's Icons.* glyphs"),
  // Font Awesome.
  _Ban(RegExp(r'\bFaIcon\('), "Font Awesome's FaIcon(...) widget"),
  _Ban(RegExp(r'\bFontAwesomeIcons\.'), "Font Awesome's FontAwesomeIcons.*"),
  // Huge Icons raw widget (the glyph constants HugeIcons.* are allowed only
  // inside the catalog itself — see the allow-list below).
  _Ban(RegExp(r'\bHugeIcon\('), "Huge Icons' raw HugeIcon(...) widget"),
  _Ban(RegExp(r'\bHugeIcons\.'), 'raw HugeIcons.* glyphs (use AppIcons.*)'),
];

/// Files that are allowed to reference the banned icon types.
const _allowList = <String>{
  // The single approved wrapper. It intentionally renders via HugeIcon, so keep
  // it exempt — the rule should never fight its own definition.
  'lib/shared/widgets/app_icon/app_icon.dart',
  // The semantic catalog — the one place a raw glyph constant is meant to
  // appear, mapped to a concept name. Everything else reaches for AppIcons.*.
  'lib/shared/widgets/app_icon/app_icons.dart',
};

/// Skips the whole file (mirrors the analyzer's `// ignore_for_file:`).
final _ignoreForFile = RegExp(r'ignore_for_file:\s*material_icons');

/// Skips the line it appears on (mirrors the analyzer's trailing `// ignore:`).
final _ignoreLine = RegExp(r'ignore:\s*material_icons');

void main() {
  final libDir = Directory('lib');
  if (!libDir.existsSync()) {
    stderr.writeln(
      'tool/check_material_icons.dart must run from the package root.',
    );
    exit(2);
  }

  final violations = <String>[];

  for (final entity in libDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;

    // Normalise to forward slashes for stable matching on Windows.
    final relative = entity.path.replaceAll(r'\', '/');
    if (relative.endsWith('.g.dart') ||
        relative.endsWith('.freezed.dart') ||
        relative.contains('/l10n/generated/') ||
        _allowList.contains(relative)) {
      continue;
    }

    final lines = entity.readAsLinesSync();
    // File-level escape hatch.
    if (lines.any(_ignoreForFile.hasMatch)) continue;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      // Line-level escape hatch: honoured as a trailing comment on the line
      // itself or as a standalone comment on the line directly above (matching
      // the analyzer's two `// ignore:` placements).
      final prev = i > 0 ? lines[i - 1] : '';
      if (_ignoreLine.hasMatch(line) || _ignoreLine.hasMatch(prev)) continue;
      for (final ban in _bans) {
        if (ban.pattern.hasMatch(line)) {
          violations.add('$relative:${i + 1} [${ban.hint}]: ${line.trim()}');
          break;
        }
      }
    }
  }

  if (violations.isEmpty) {
    stdout.writeln(
      '✓ Icons clean — everything renders through AppIcon with an '
      'AppIcons.*/AppImages.* name.',
    );
    exit(0);
  }

  stderr
    ..writeln('✗ Banned icon usage found. Use AppIcon with an AppIcons.* /')
    ..writeln(
      '  AppImages.* name (see lib/shared/widgets/app_icon/app_icon.dart).',
    )
    ..writeln()
    ..writeln('  Found ${violations.length} usage(s):');
  for (final v in violations) {
    stderr.writeln('    $v');
  }
  exit(1);
}
