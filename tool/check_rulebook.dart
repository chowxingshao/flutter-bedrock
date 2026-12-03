import 'dart:io';

// Keeps docs/rules/*.md honest. Every `## ` rule needs an `Incorrect:` and a
// `Correct:` code block and exactly one `**Enforced by:**` or
// `**Convention:**` line. In an "Enforced by" line every backticked path must
// exist, and every `(case `name`)` after a path must appear verbatim in that
// file. Every rule page must be linked from docs/README.md, and CLAUDE.md
// must mention docs/rules/.
//
// Run with `dart run tool/check_rulebook.dart`; CI runs it through
// test/tool/docs_rulebook_test.dart.

final _reference = RegExp(r'(\(case\s+)?`([^`]+)`');

class _Rule {
  _Rule(this.title);

  final String title;
  final lines = <String>[];
  final prose = <String>[];
}

List<_Rule> _splitRules(String markdown) {
  final rules = <_Rule>[];
  var inFence = false;
  for (final line in markdown.replaceAll('\r\n', '\n').split('\n')) {
    final isFence = line.trimLeft().startsWith('```');
    if (!inFence && !isFence && line.startsWith('## ')) {
      rules.add(_Rule(line.substring(3).trim()));
      continue;
    }
    if (isFence) inFence = !inFence;
    if (rules.isEmpty) continue;
    rules.last.lines.add(line);
    if (!inFence && !isFence) rules.last.prose.add(line);
  }
  return rules;
}

bool _hasBlockAfter(List<String> lines, String label) {
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].trim() != label) continue;
    for (var j = i + 1; j < lines.length; j++) {
      if (lines[j].trim().isEmpty) continue;
      if (lines[j].trimLeft().startsWith('```')) return true;
      break;
    }
  }
  return false;
}

Iterable<String> _referenceProblems(
  String where,
  String line,
  bool Function(String path) exists,
  String Function(String path) read,
) sync* {
  String? path;
  var paths = 0;
  for (final match in _reference.allMatches(line)) {
    final value = match.group(2)!;
    if (match.group(1) == null) {
      path = value;
      paths++;
      if (!exists(value)) yield '$where names $value, which does not exist';
    } else if (path == null) {
      yield '$where has a case before any path';
    } else if (exists(path) && !read(path).contains(value)) {
      yield '$where: case "$value" is not in $path';
    }
  }
  if (paths == 0) yield '$where: "Enforced by" names no check';
}

/// Problems in one rule page. [exists] and [read] take repo-relative paths.
List<String> rulePageProblems(
  String file,
  String markdown, {
  required bool Function(String path) exists,
  required String Function(String path) read,
}) {
  final problems = <String>[];
  final rules = _splitRules(markdown);
  if (rules.isEmpty) problems.add('$file has no "## " rules');
  for (final rule in rules) {
    final where = '$file "${rule.title}"';
    if (!_hasBlockAfter(rule.lines, 'Incorrect:')) {
      problems.add('$where needs an "Incorrect:" line and a code block');
    }
    if (!_hasBlockAfter(rule.lines, 'Correct:')) {
      problems.add('$where needs a "Correct:" line and a code block');
    }
    final enforced = [
      for (final line in rule.prose)
        if (line.startsWith('**Enforced by:**')) line,
    ];
    final conventions = rule.prose
        .where((line) => line.startsWith('**Convention:**'))
        .length;
    if (enforced.length + conventions != 1) {
      problems.add(
        '$where needs exactly one "**Enforced by:**" or "**Convention:**" '
        'line',
      );
    }
    for (final line in enforced) {
      problems.addAll(_referenceProblems(where, line, exists, read));
    }
  }
  return problems;
}

/// Every problem in the repo at [root]'s rulebook.
List<String> rulebookProblems(Directory root) {
  bool exists(String path) => File('${root.path}/$path').existsSync();
  String read(String path) => File('${root.path}/$path').readAsStringSync();

  final directory = Directory('${root.path}/docs/rules');
  if (!directory.existsSync()) return ['docs/rules/ is missing'];
  final pages =
      directory
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.md'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final problems = <String>[];
  if (pages.isEmpty) problems.add('docs/rules/ has no pages');
  final index = exists('docs/README.md') ? read('docs/README.md') : '';
  for (final page in pages) {
    final name = page.uri.pathSegments.last;
    problems.addAll(
      rulePageProblems(
        'docs/rules/$name',
        page.readAsStringSync(),
        exists: exists,
        read: read,
      ),
    );
    if (!index.contains('rules/$name')) {
      problems.add('docs/README.md does not link rules/$name');
    }
  }
  if (!exists('CLAUDE.md') || !read('CLAUDE.md').contains('docs/rules/')) {
    problems.add('CLAUDE.md does not mention docs/rules/');
  }
  return problems;
}

void main() {
  final problems = rulebookProblems(Directory.current);
  if (problems.isEmpty) {
    stdout.writeln(
      'Rulebook clean: every rule names a real check or is a convention.',
    );
    return;
  }
  stderr
    ..writeln(problems.join('\n'))
    ..writeln('\n${problems.length} rulebook problem(s). See docs/rules/.');
  exitCode = 1;
}
