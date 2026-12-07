import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/hooks.dart';
import '../../tool/install_hooks.dart';

void main() {
  group('commit-msg', () {
    for (final message in [
      'feat: add notes',
      'fix(items): keep the query after refresh',
      'feat(api)!: drop v1 endpoints',
      'ci(deps/actions): bump checkout',
      'docs: x\n\nLonger body.\n\nCo-Authored-By: A <a@example.test>',
      '# Please enter the commit message\nchore: tidy\n',
      'chore: tidy\r\n',
      'Merge branch main into feat/x',
      'Revert "feat: add notes"',
      'fixup! feat: add notes',
      'squash! feat: add notes',
      'amend! feat: add notes',
    ]) {
      final name = message.replaceAll('\n', r'\n').replaceAll('\r', r'\r');
      test('accepts $name', () {
        expect(commitMessageProblem(message), isNull);
      });
    }

    for (final message in [
      'add notes',
      'feature: add notes',
      'Feat: add notes',
      'feat:',
      'feat: ',
      'feat:add notes',
      'feat(Items): add notes',
      '',
      '# only a comment\n',
    ]) {
      test('rejects "${message.replaceAll('\n', r'\n')}"', () {
        expect(commitMessageProblem(message), isNotNull);
      });
    }

    test('the rejection names the format and an example', () {
      final problem = commitMessageProblem('add notes')!;
      expect(problem, contains('type(optional-scope)!: summary'));
      expect(problem, contains('Example: fix(items):'));
    });

    group('strict (CI)', () {
      for (final message in [
        'fixup! feat: add notes',
        'squash! feat: add notes',
        'amend! feat: add notes',
      ]) {
        test('rejects $message', () {
          final problem = commitMessageProblem(message, strict: true);
          expect(problem, contains('autosquash'));
        });
      }

      for (final message in [
        'feat: add notes',
        'Merge pull request #8 from owner/feat/x',
        'Merge branch main into feat/x',
        'Revert "feat: add notes"',
      ]) {
        test('accepts $message', () {
          expect(commitMessageProblem(message, strict: true), isNull);
        });
      }

      test('still rejects a non-conventional header', () {
        expect(commitMessageProblem('add notes', strict: true), isNotNull);
      });
    });

    test('commitHeader skips comments and blank lines', () {
      expect(commitHeader('\n# comment\n  \nfeat: x  \nbody'), 'feat: x');
      expect(commitHeader('# only\n'), '');
    });
  });

  group('staged paths', () {
    test('code paths trigger the checks; docs-only does not', () {
      for (final path in [
        'lib/main.dart',
        'test/x_test.dart',
        'tool/generate.dart',
        'packages/bedrock_api/lib/x.dart',
        'android/app/build.gradle.kts',
        'ios/Runner/Info.plist',
        'integration_test/bedrock_test.dart',
        'pubspec.yaml',
        'analysis_options.yaml',
        'lib/l10n/app_en.arb',
        'test_driver/integration_test.dart',
        'l10n.yaml',
        'pubspec.lock',
        'dart_test.yaml',
        'build.yaml',
        'assets/images/logo.png',
      ]) {
        expect(isCodePath(path), isTrue, reason: path);
      }
      for (final path in [
        'docs/README.md',
        'CHANGELOG.md',
        'README.md',
        '.github/workflows/ci.yml',
        'CLAUDE.md',
      ]) {
        expect(isCodePath(path), isFalse, reason: path);
      }
    });

    test('format targets mirror CI roots and skip generated files', () {
      expect(
        formatTargets([
          'lib/a.dart',
          'lib/a.g.dart',
          'lib/b.freezed.dart',
          'lib/l10n/generated/app_localizations.dart',
          'test/a_test.dart',
          'tool/x.dart',
          'integration_test/y.dart',
          'test_driver/z.dart',
          'packages/bedrock_api/lib/x.dart',
          'docs/a.md',
          'lib/l10n/app_en.arb',
        ]),
        [
          'lib/a.dart',
          'test/a_test.dart',
          'tool/x.dart',
          'integration_test/y.dart',
          'test_driver/z.dart',
        ],
      );
    });

    test('pre-commit runs format, analyze, then the four guards', () {
      expect(preCommitSteps(['lib/a.dart']).map((s) => s.label), [
        'format',
        'analyze',
        'check_architecture',
        'check_native_config',
        'check_design_tokens',
        'check_material_icons',
      ]);
      expect(preCommitSteps([]).first.label, 'analyze');
      expect(preCommitSteps([]).first.arguments, [
        'analyze',
        '--fatal-infos',
        '--fatal-warnings',
      ]);
    });
  });

  group('pre-push', () {
    const a = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
    const b = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

    test('parses git stdin lines', () {
      final updates = parsePushUpdates(
        'refs/heads/x $a refs/heads/x $b\n\nrefs/heads/y $zeroSha refs/heads/y $a\n',
      );
      expect(updates, hasLength(2));
      expect(updates.first.localSha, a);
      expect(updates.first.remoteSha, b);
      expect(updates.last.localSha, zeroSha);
    });

    List<String>? docs(String base, String head) => ['docs/x.md'];
    List<String>? code(String base, String head) => ['lib/a.dart'];
    String? noBase(String sha) => null;
    String? mainBase(String sha) => b;

    test('a docs-only push skips the tests', () {
      expect(
        prePushNeedsTests(
          parsePushUpdates('refs/heads/x $a refs/heads/x $b'),
          newBranchBase: noBase,
          changedPaths: docs,
        ),
        isFalse,
      );
    });

    test('a code change runs the tests', () {
      expect(
        prePushNeedsTests(
          parsePushUpdates('refs/heads/x $a refs/heads/x $b'),
          newBranchBase: noBase,
          changedPaths: code,
        ),
        isTrue,
      );
    });

    test('an existing branch diffs from the remote sha', () {
      final ranges = <String>[];
      prePushNeedsTests(
        parsePushUpdates('refs/heads/x $a refs/heads/x $b'),
        newBranchBase: noBase,
        changedPaths: (base, head) {
          ranges.add('$base..$head');
          return ['docs/x.md'];
        },
      );
      expect(ranges, ['$b..$a']);
    });

    test('a new branch diffs from its base on main', () {
      final ranges = <String>[];
      prePushNeedsTests(
        parsePushUpdates('refs/heads/x $a refs/heads/x $zeroSha'),
        newBranchBase: mainBase,
        changedPaths: (base, head) {
          ranges.add('$base..$head');
          return ['docs/x.md'];
        },
      );
      expect(ranges, ['$b..$a']);
    });

    test('an unresolved base or a git error runs the tests', () {
      expect(
        prePushNeedsTests(
          parsePushUpdates('refs/heads/x $a refs/heads/x $zeroSha'),
          newBranchBase: noBase,
          changedPaths: docs,
        ),
        isTrue,
      );
      expect(
        prePushNeedsTests(
          parsePushUpdates('refs/heads/x $a refs/heads/x $b'),
          newBranchBase: noBase,
          changedPaths: (base, head) => null,
        ),
        isTrue,
      );
    });

    test('a branch deletion or an empty push runs nothing', () {
      expect(
        prePushNeedsTests(
          parsePushUpdates('(delete) $zeroSha refs/heads/x $b'),
          newBranchBase: noBase,
          changedPaths: code,
        ),
        isFalse,
      );
      expect(
        prePushNeedsTests(
          const [],
          newBranchBase: noBase,
          changedPaths: code,
        ),
        isFalse,
      );
    });

    test('the step is the full test suite', () {
      expect(prePushStep.executable, 'flutter');
      expect(prePushStep.arguments, ['test', '--no-pub']);
    });

    test('git hook variables are not passed to the tests', () {
      expect(
        withoutGitVariables({
          'GIT_DIR': '.git',
          'GIT_INDEX_FILE': 'x',
          'PATH': '/bin',
        }),
        {'PATH': '/bin'},
      );
    });
  });

  group('install_hooks', () {
    late Directory repo;

    String? hooksPathOf(Directory dir) {
      final result = Process.runSync('git', [
        '-C',
        dir.path,
        'config',
        '--get',
        'core.hooksPath',
      ]);
      return result.exitCode == 0 ? (result.stdout as String).trim() : null;
    }

    setUp(() {
      repo = Directory.systemTemp.createTempSync('bedrock-hooks-');
      Process.runSync('git', ['init', '-q', repo.path]);
    });
    tearDown(() => repo.deleteSync(recursive: true));

    test('installs, uninstalls, and is idempotent', () {
      Directory('${repo.path}/.githooks').createSync();
      final sink = StringBuffer();
      expect(installHooks(repo, out: sink, err: sink), 0);
      expect(hooksPathOf(repo), '.githooks');
      expect(installHooks(repo, out: sink, err: sink), 0);
      expect(installHooks(repo, uninstall: true, out: sink, err: sink), 0);
      expect(hooksPathOf(repo), isNull);
      expect(installHooks(repo, uninstall: true, out: sink, err: sink), 0);
    });

    test('fails without a .githooks directory', () {
      final err = StringBuffer();
      expect(installHooks(repo, out: StringBuffer(), err: err), 1);
      expect(err.toString(), contains('.githooks'));
    });

    test('fails outside a git work tree', () {
      final plain = Directory.systemTemp.createTempSync('bedrock-no-git-');
      addTearDown(() => plain.deleteSync(recursive: true));
      final err = StringBuffer();
      expect(installHooks(plain, out: StringBuffer(), err: err), 1);
      expect(err.toString(), contains('Not a git work tree'));
    });
  });

  test('committed hook shims call tool/hooks.dart', () {
    for (final hook in ['pre-commit', 'commit-msg', 'pre-push']) {
      final shim = File('.githooks/$hook').readAsStringSync();
      expect(shim, startsWith('#!/bin/sh\n'));
      expect(shim, contains('dart run tool/hooks.dart $hook'));
    }
  });

  // tool/verify_generators.dart runs the suite in a copy of the project
  // without .git, where the index cannot be read.
  final insideGit = () {
    try {
      final probe = Process.runSync('git', [
        'rev-parse',
        '--is-inside-work-tree',
      ]);
      return probe.exitCode == 0 && (probe.stdout as String).trim() == 'true';
    } on ProcessException {
      return false;
    }
  }();

  test(
    'committed hook shims are executable in the git index',
    () {
      final index = Process.runSync('git', ['ls-files', '-s', '.githooks']);
      final lines = (index.stdout as String).trim().split('\n');
      expect(lines, hasLength(3));
      for (final line in lines) {
        expect(line, startsWith('100755'), reason: line);
      }
    },
    skip: insideGit
        ? false
        : 'not inside a git work tree (for example the generator verification '
              'copy), so the index modes cannot be read',
  );
}
