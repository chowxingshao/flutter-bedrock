import 'dart:convert';
import 'dart:io';

// Git hook logic, called by the shims in .githooks/ (installed with
// `dart run tool/install_hooks.dart`; see docs/contributing.md).
//
//   pre-commit: when code is staged, format-check the staged Dart files, then
//               dart analyze, then the four guard scripts. Docs-only commits
//               skip everything.
//   commit-msg: the first line must be a Conventional Commit.
//   pre-push:   when the pushed commits change code, flutter test. Docs-only
//               pushes and branch deletions skip it.
//
// Skip once with `git commit --no-verify` / `git push --no-verify`, or set
// BEDROCK_SKIP_HOOKS=1.
// CI re-runs the pre-commit checks, so skipping them never lets a violation
// merge. CI also checks every commit message (tool/check_commits.dart), more
// strictly than commit-msg: it rejects fixup!/squash!/amend! commits too.

const conventionalTypes = [
  'feat',
  'fix',
  'docs',
  'style',
  'refactor',
  'perf',
  'test',
  'build',
  'ci',
  'chore',
  'revert',
];

final _conventional = RegExp(
  '^(${conventionalTypes.join('|')})'
  r'(\([a-z0-9_./-]+\))?!?: \S.*$',
);
final _gitGenerated = RegExp('^(Merge |Revert "|fixup! |squash! |amend! )');
final _autosquash = RegExp('^(fixup|squash|amend)! ');

/// The first line of [message] that is neither blank nor a `#` comment,
/// right-trimmed; empty when there is none.
String commitHeader(String message) => message
    .split('\n')
    .map((line) => line.trimRight())
    .firstWhere(
      (line) => line.trim().isNotEmpty && !line.startsWith('#'),
      orElse: () => '',
    );

/// Null when [message] is acceptable, otherwise the reason it is not.
///
/// [strict] is CI's mode (tool/check_commits.dart): autosquash commits
/// (`fixup!`, `squash!`, `amend!`) fail too, because merge commits would carry
/// them onto main. The local commit-msg hook is lenient so `git commit
/// --fixup` keeps working while a branch is in progress.
String? commitMessageProblem(String message, {bool strict = false}) {
  final header = commitHeader(message);
  if (header.isEmpty) return 'The commit message is empty.';
  if (strict && _autosquash.hasMatch(header)) {
    return 'The first line "$header" is an autosquash commit.\n'
        'Squash it into the commit it fixes before review: '
        'git rebase -i --autosquash <base>';
  }
  if (_gitGenerated.hasMatch(header) || _conventional.hasMatch(header)) {
    return null;
  }
  return 'The first line "$header" is not a Conventional Commit.\n'
      'Expected: type(optional-scope)!: summary, where type is one of '
      '${conventionalTypes.join(', ')} (lowercase).\n'
      'Example: fix(items): keep the search query after a refresh';
}

const _codeRoots = [
  'lib/',
  'test/',
  'tool/',
  'packages/',
  'android/',
  'ios/',
  'integration_test/',
  'test_driver/',
  'assets/',
];
const _codeFiles = {
  'pubspec.yaml',
  'pubspec.lock',
  'analysis_options.yaml',
  'l10n.yaml',
  'dart_test.yaml',
  'build.yaml',
};

/// Whether staging [path] should run the pre-commit checks.
bool isCodePath(String path) =>
    _codeRoots.any(path.startsWith) ||
    _codeFiles.contains(path) ||
    path.endsWith('.arb');

/// Generated Dart that build_runner / gen-l10n own.
bool isGeneratedDart(String path) =>
    path.endsWith('.g.dart') ||
    path.endsWith('.freezed.dart') ||
    path.startsWith('lib/l10n/generated/');

/// The same roots CI format-checks (`.github/workflows/ci.yml`).
const _formatRoots = [
  'lib/',
  'test/',
  'tool/',
  'integration_test/',
  'test_driver/',
];

/// Staged Dart files the format check covers.
List<String> formatTargets(Iterable<String> staged) => [
  for (final path in staged)
    if (path.endsWith('.dart') &&
        _formatRoots.any(path.startsWith) &&
        !isGeneratedDart(path))
      path,
];

typedef HookStep = ({
  String label,
  String executable,
  List<String> arguments,
  String fix,
});

const _guards = [
  'check_architecture',
  'check_native_config',
  'check_design_tokens',
  'check_material_icons',
];

/// The pre-commit checks, in order. Format runs only when [formatFiles] is
/// non-empty.
List<HookStep> preCommitSteps(List<String> formatFiles) => [
  if (formatFiles.isNotEmpty)
    (
      label: 'format',
      executable: 'dart',
      arguments: [
        'format',
        '--output=none',
        '--set-exit-if-changed',
        ...formatFiles,
      ],
      fix: 'dart format ${formatFiles.join(' ')}',
    ),
  (
    label: 'analyze',
    executable: 'dart',
    arguments: const ['analyze', '--fatal-infos', '--fatal-warnings'],
    fix: 'dart analyze --fatal-infos --fatal-warnings',
  ),
  for (final guard in _guards)
    (
      label: guard,
      executable: 'dart',
      arguments: ['run', 'tool/$guard.dart'],
      fix: 'dart run tool/$guard.dart',
    ),
];

/// The all-zero object name git uses for "no commit" in hook input.
const zeroSha = '0000000000000000000000000000000000000000';

typedef PushUpdate = ({
  String localRef,
  String localSha,
  String remoteRef,
  String remoteSha,
});

/// Parses the pre-push hook's stdin: one line per ref being pushed, as
/// `<local ref> <local sha> <remote ref> <remote sha>`.
List<PushUpdate> parsePushUpdates(String input) => [
  for (final line in input.split('\n'))
    if (line.trim().split(RegExp(r'\s+')) case [
      final localRef,
      final localSha,
      final remoteRef,
      final remoteSha,
    ])
      (
        localRef: localRef,
        localSha: localSha,
        remoteRef: remoteRef,
        remoteSha: remoteSha,
      ),
];

/// Whether the pushed [updates] need the test run.
///
/// A deletion contributes nothing. An existing remote branch is compared from
/// its remote SHA; a new one from [newBranchBase] (the merge-base with
/// origin/main). Any changed path that [isCodePath] accepts means test, and so
/// does anything unresolved: a null base or a null [changedPaths] (git error).
bool prePushNeedsTests(
  List<PushUpdate> updates, {
  required String? Function(String localSha) newBranchBase,
  required List<String>? Function(String base, String head) changedPaths,
}) {
  for (final update in updates) {
    if (update.localSha == zeroSha) continue;
    final base = update.remoteSha == zeroSha
        ? newBranchBase(update.localSha)
        : update.remoteSha;
    if (base == null) return true;
    final paths = changedPaths(base, update.localSha);
    if (paths == null || paths.any(isCodePath)) return true;
  }
  return false;
}

const HookStep prePushStep = (
  label: 'flutter test',
  executable: 'flutter',
  arguments: ['test', '--no-pub'],
  fix: 'flutter test --no-pub',
);

/// [environment] without git's hook variables (GIT_DIR, GIT_INDEX_FILE, ...).
/// Tests that create temporary repositories would otherwise act on this
/// repository instead.
Map<String, String> withoutGitVariables(Map<String, String> environment) => {
  for (final entry in environment.entries)
    if (!entry.key.toUpperCase().startsWith('GIT_')) entry.key: entry.value,
};

Future<int> _preCommit() async {
  Future<List<String>?> stagedPaths(String filter) async {
    final result = await Process.run('git', [
      'diff',
      '--cached',
      '--name-only',
      '--no-renames',
      '--diff-filter=$filter',
      '-z',
    ]);
    if (result.exitCode != 0) {
      stderr.write(result.stderr);
      return null;
    }
    return (result.stdout as String)
        .split('\x00')
        .where((path) => path.isNotEmpty)
        .toList();
  }

  // Deletions count when deciding whether code changed (a removed file can
  // leave dangling imports), but only files that still exist can be formatted.
  final changed = await stagedPaths('ACMRD');
  final present = await stagedPaths('ACMR');
  if (changed == null || present == null) return 1;
  if (!changed.any(isCodePath)) return 0;
  for (final step in preCommitSteps(formatTargets(present))) {
    stdout.writeln('pre-commit: ${step.label}');
    final process = await Process.start(
      step.executable,
      step.arguments,
      runInShell: Platform.isWindows,
      mode: ProcessStartMode.inheritStdio,
    );
    if (await process.exitCode != 0) {
      stderr.writeln(
        '\npre-commit: ${step.label} failed. Fix it, or reproduce with:\n'
        '  ${step.fix}\n'
        'Skip once with git commit --no-verify (CI still runs every check).',
      );
      return 1;
    }
  }
  return 0;
}

Future<int> _prePush() async {
  String? gitOut(List<String> args) {
    final result = Process.runSync('git', args);
    return result.exitCode == 0 ? (result.stdout as String).trim() : null;
  }

  final input = await stdin.transform(utf8.decoder).join();
  final needed = prePushNeedsTests(
    parsePushUpdates(input),
    newBranchBase: (sha) => gitOut(['merge-base', sha, 'origin/main']),
    changedPaths: (base, head) => gitOut([
      'diff',
      '--name-only',
      '--no-renames',
      '-z',
      base,
      head,
    ])?.split('\x00').where((path) => path.isNotEmpty).toList(),
  );
  if (!needed) return 0;
  stdout.writeln('pre-push: ${prePushStep.label}');
  final process = await Process.start(
    prePushStep.executable,
    prePushStep.arguments,
    runInShell: Platform.isWindows,
    environment: withoutGitVariables(Platform.environment),
    includeParentEnvironment: false,
  );
  // Not inheritStdio: git hands the hook a spent stdin pipe, which breaks
  // flutter.bat on Windows. The child gets its own (closed) stdin instead.
  await process.stdin.close();
  await Future.wait([
    stdout.addStream(process.stdout),
    stderr.addStream(process.stderr),
  ]);
  if (await process.exitCode != 0) {
    stderr.writeln(
      '\npre-push: ${prePushStep.label} failed. Fix it, or reproduce with:\n'
      '  ${prePushStep.fix}\n'
      'Skip once with git push --no-verify or BEDROCK_SKIP_HOOKS=1 '
      '(CI still runs every test).',
    );
    return 1;
  }
  return 0;
}

Future<void> main(List<String> args) async {
  if (Platform.environment['BEDROCK_SKIP_HOOKS'] == '1') return;
  switch (args.isEmpty ? null : args.first) {
    case 'pre-commit':
      exitCode = await _preCommit();
    case 'commit-msg':
      if (args.length < 2) {
        stderr.writeln('commit-msg: missing the message file argument.');
        exitCode = 2;
        return;
      }
      final problem = commitMessageProblem(File(args[1]).readAsStringSync());
      if (problem != null) {
        stderr
          ..writeln(problem)
          ..writeln('Skip once with git commit --no-verify.');
        exitCode = 1;
      }
    case 'pre-push':
      exitCode = await _prePush();
    default:
      stderr.writeln(
        'Usage: dart run tool/hooks.dart <pre-commit|commit-msg|pre-push> [args]',
      );
      exitCode = 2;
  }
}
