import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_rulebook.dart';

const _good = '''
# Sample rules

Intro text.

## Use the token

Why it matters.

Incorrect:

```dart
bad();
```

Correct:

```dart
good();
```

**Enforced by:** `tool/a.dart` (case `flags x`) (case `flags y`), `tool/b.dart`
''';

void main() {
  final files = <String, String>{
    'tool/a.dart': "test('flags x', () {}); test('flags y', () {});",
    'tool/b.dart': '',
  };
  List<String> check(String markdown) => rulePageProblems(
    'docs/rules/sample.md',
    markdown,
    exists: files.containsKey,
    read: (path) => files[path]!,
  );

  test('a well-formed rule passes', () {
    expect(check(_good), isEmpty);
  });

  test('a convention rule passes', () {
    expect(
      check(
        _good.replaceFirst(
          RegExp(r'\*\*Enforced by:\*\*.*'),
          '**Convention:** checked in review.',
        ),
      ),
      isEmpty,
    );
  });

  test('a missing Correct block fails', () {
    expect(
      check(_good.replaceFirst('Correct:\n\n```dart\ngood();\n```\n', '')),
      contains(contains('needs a "Correct:" line')),
    );
  });

  test('two status lines fail', () {
    expect(
      check('$_good\n**Convention:** also this.\n'),
      contains(contains('exactly one')),
    );
  });

  test('a missing status line fails', () {
    expect(
      check(_good.replaceFirst(RegExp(r'\*\*Enforced by:\*\*.*'), '')),
      contains(contains('exactly one')),
    );
  });

  test('a path that does not exist fails', () {
    expect(
      check(_good.replaceFirst('`tool/b.dart`', '`tool/missing.dart`')),
      contains(contains('tool/missing.dart, which does not exist')),
    );
  });

  test('a case that is not in its file fails', () {
    expect(
      check(_good.replaceFirst('`flags y`', '`flags z`')),
      contains(contains('case "flags z" is not in tool/a.dart')),
    );
  });

  test('a heading inside a code block is not a rule', () {
    expect(
      check(_good.replaceFirst('bad();', '## not a rule\nbad();')),
      isEmpty,
    );
  });

  test('a page without rules fails', () {
    expect(check('# Empty\n'), contains(contains('has no "## " rules')));
  });

  test('the repo rulebook is consistent', () {
    final problems = rulebookProblems(Directory.current);
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
