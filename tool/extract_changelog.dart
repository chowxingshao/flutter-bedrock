// Extract release notes for a tag from CHANGELOG.md.
//
// CHANGELOG.md is the single place this template records what changed (the
// first golden rule in CLAUDE.md), so it is also the right source for a
// GitHub Release body — rather than an auto-generated commit list, which
// describes the diff instead of the change.
//
// Entries are headed `## YYYY-MM-DD`, newest first. This prints the most
// recent section, which is the one a tag pushed today refers to. Everything
// up to the next `## ` heading is included verbatim.
//
// Usage:
//   dart run tool/extract_changelog.dart v1.2.3        # -> stdout
//   dart run tool/extract_changelog.dart v1.2.3 --date=2026-09-22
//
// Never fails the build: a release should not be blocked because a heading
// was formatted unexpectedly. When no section can be found it prints a short
// fallback body and still exits 0.
import 'dart:io';

/// Matches a dated section heading, e.g. `## 2026-09-22`.
final _sectionHeading = RegExp(r'^##\s+(\d{4}-\d{2}-\d{2})\s*$');

/// Matches any level-2 heading, which is what ends a section.
final _anyHeading = RegExp(r'^##\s+\S');

void main(List<String> args) {
  final tag = args.isNotEmpty && !args.first.startsWith('--')
      ? args.first
      : '(untagged)';
  final wantedDate = args
      .firstWhere((a) => a.startsWith('--date='), orElse: () => '')
      .replaceFirst('--date=', '');

  final file = File('CHANGELOG.md');
  if (!file.existsSync()) {
    stdout.writeln(_fallback(tag, 'CHANGELOG.md was not found.'));
    return;
  }

  final section = _extract(file.readAsLinesSync(), wantedDate);
  if (section == null) {
    stdout.writeln(
      _fallback(
        tag,
        wantedDate.isEmpty
            ? 'No `## YYYY-MM-DD` section was found in CHANGELOG.md.'
            : 'No `## $wantedDate` section was found in CHANGELOG.md.',
      ),
    );
    return;
  }

  stdout
    ..writeln('## $tag')
    ..writeln()
    ..writeln('Released from the CHANGELOG entry dated ${section.date}.')
    ..writeln()
    ..writeln(section.body.trim());
}

/// One dated CHANGELOG section.
class _Section {
  const _Section(this.date, this.body);

  final String date;
  final String body;
}

/// Returns the section for [wantedDate], or the newest one when it is empty.
_Section? _extract(List<String> lines, String wantedDate) {
  for (var i = 0; i < lines.length; i++) {
    final match = _sectionHeading.firstMatch(lines[i]);
    if (match == null) continue;
    final date = match.group(1)!;
    if (wantedDate.isNotEmpty && date != wantedDate) continue;

    final body = StringBuffer();
    for (var j = i + 1; j < lines.length; j++) {
      if (_anyHeading.hasMatch(lines[j])) break;
      body.writeln(lines[j]);
    }
    return _Section(date, body.toString());
  }
  return null;
}

/// A body that is still useful when the changelog could not be parsed.
String _fallback(String tag, String reason) =>
    '''
## $tag

$reason

See [CHANGELOG.md](CHANGELOG.md) for the full history.''';
