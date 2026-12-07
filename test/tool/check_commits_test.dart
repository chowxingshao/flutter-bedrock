import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_commits.dart';

void main() {
  group('parseGitLog', () {
    test('splits records and fields', () {
      final commits = parseGitLog(
        'aaa\x1ffeat: one\n\nbody\n\x00bbb\x1ffix: two\n\x00',
      );
      expect(commits.map((c) => c.sha), ['aaa', 'bbb']);
      expect(commits.first.message, 'feat: one\n\nbody\n');
    });

    test('empty output is no commits', () {
      expect(parseGitLog(''), isEmpty);
    });
  });

  test('commitProblems is strict and names the header', () {
    final problems = commitProblems([
      (sha: 'a1', message: 'feat: fine'),
      (sha: 'b2', message: 'fixup! feat: fine'),
      (sha: 'c3', message: 'wip'),
    ]);
    expect(problems.map((p) => p.sha), ['b2', 'c3']);
    expect(problems.last.header, 'wip');
  });

  group('runCheckCommits on a real repository', () {
    late Directory repo;
    late String base;

    String git(List<String> args) {
      final result = Process.runSync('git', [
        '-C',
        repo.path,
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.test',
        '-c',
        'commit.gpgsign=false',
        '-c',
        'core.hooksPath=/dev/null',
        ...args,
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      return (result.stdout as String).trim();
    }

    void commit(String message) =>
        git(['commit', '-q', '--allow-empty', '-m', message]);

    setUp(() {
      repo = Directory.systemTemp.createTempSync('bedrock-commits-');
      git(['init', '-q', '-b', 'main']);
      commit('chore: start');
      base = git(['rev-parse', 'HEAD']);
    });
    tearDown(() => repo.deleteSync(recursive: true));

    int run(List<String> args, StringBuffer out, {String? summary}) =>
        runCheckCommits(
          args,
          root: repo,
          out: out,
          err: out,
          summaryPath: summary,
        );

    test('passes conventional commits and ignores merges', () {
      git(['switch', '-q', '-c', 'feat/x']);
      commit('feat: add x');
      git(['switch', '-q', 'main']);
      commit('docs: note');
      git(['merge', '-q', '--no-ff', 'feat/x', '-m', 'not conventional']);
      final head = git(['rev-parse', 'HEAD']);
      final out = StringBuffer();
      expect(run([base, head], out), 0, reason: '$out');
    });

    test('fails and lists every bad commit, also in the summary', () {
      commit('feat: good');
      commit('bad message');
      commit('fixup! feat: good');
      final head = git(['rev-parse', 'HEAD']);
      final summary = File('${repo.path}/summary.md');
      final out = StringBuffer();
      expect(run([base, head], out, summary: summary.path), 1);
      expect(out.toString(), contains('2 of 3 commit(s) fail'));
      expect(out.toString(), contains('bad message'));
      expect(out.toString(), contains('fixup! feat: good'));
      expect(summary.readAsStringSync(), contains('bad message'));
    });

    test('an empty range passes', () {
      final out = StringBuffer();
      expect(run([base, base], out), 0);
    });

    test('bad arguments and unknown revisions exit 2', () {
      final out = StringBuffer();
      expect(run([base], out), 2);
      expect(run([base, 'no-such-revision'], out), 2);
    });
  });
}
