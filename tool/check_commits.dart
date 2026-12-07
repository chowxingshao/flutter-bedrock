import 'dart:io';

import 'hooks.dart';

// Checks that every non-merge commit in a range is a Conventional Commit, in
// strict mode (fixup!/squash!/amend! fail too). CI runs it on every pull
// request (docs/ci-cd.md); the local commit-msg hook uses the same rules,
// leniently.
//
//   dart run tool/check_commits.dart <base> <head>
//
// Exit codes: 0 all good (or no commits), 1 a commit fails, 2 bad arguments
// or a git error.

typedef LoggedCommit = ({String sha, String message});
typedef CommitProblem = ({String sha, String header, String problem});

/// Parses `git log -z --format=%H%x1f%B`: records end with NUL, and the SHA is
/// separated from the message by a unit separator (0x1f).
List<LoggedCommit> parseGitLog(String output) => [
  for (final record in output.split('\x00'))
    if (record.contains('\x1f'))
      (
        sha: record.substring(0, record.indexOf('\x1f')).trim(),
        message: record.substring(record.indexOf('\x1f') + 1),
      ),
];

/// The commits in [commits] whose message fails the strict check.
List<CommitProblem> commitProblems(Iterable<LoggedCommit> commits) => [
  for (final commit in commits)
    if (commitMessageProblem(commit.message, strict: true) case final problem?)
      (
        sha: commit.sha,
        header: commitHeader(commit.message),
        problem: problem,
      ),
];

int runCheckCommits(
  List<String> args, {
  Directory? root,
  StringSink? out,
  StringSink? err,
  String? summaryPath,
}) {
  final o = out ?? stdout;
  final e = err ?? stderr;
  if (args.length != 2) {
    e.writeln('Usage: dart run tool/check_commits.dart <base> <head>');
    return 2;
  }
  final log = Process.runSync('git', [
    if (root != null) ...['-C', root.path],
    'log',
    '--no-merges',
    '-z',
    '--format=%H%x1f%B',
    '${args[0]}..${args[1]}',
  ]);
  if (log.exitCode != 0) {
    e.write(log.stderr);
    return 2;
  }
  final commits = parseGitLog(log.stdout as String);
  final problems = commitProblems(commits);
  if (problems.isEmpty) {
    o.writeln(
      '${commits.length} commit(s) checked; all are Conventional Commits.',
    );
    return 0;
  }
  o.writeln('${problems.length} of ${commits.length} commit(s) fail:');
  for (final p in problems) {
    final short = p.sha.length > 7 ? p.sha.substring(0, 7) : p.sha;
    o
      ..writeln()
      ..writeln('$short ${p.header}')
      ..writeln(p.problem);
  }
  o
    ..writeln()
    ..writeln(
      'Reword them (git rebase -i <base>, then "reword"), squash fixups, '
      'and push again. Format: docs/contributing.md#branches-and-commits',
    );
  if (summaryPath != null && summaryPath.isNotEmpty) {
    final summary = StringBuffer()
      ..writeln('### Commits that are not Conventional Commits')
      ..writeln();
    for (final p in problems) {
      final short = p.sha.length > 7 ? p.sha.substring(0, 7) : p.sha;
      summary.writeln('- `$short` ${p.header}');
    }
    summary
      ..writeln()
      ..writeln('See docs/contributing.md#branches-and-commits.');
    File(summaryPath).writeAsStringSync('$summary', mode: FileMode.append);
  }
  return 1;
}

void main(List<String> args) {
  exitCode = runCheckCommits(
    args,
    summaryPath: Platform.environment['GITHUB_STEP_SUMMARY'],
  );
}
