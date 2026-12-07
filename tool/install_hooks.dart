import 'dart:io';

// Points git at the committed hooks in .githooks/ (docs/contributing.md).
//
//   dart run tool/install_hooks.dart              # install
//   dart run tool/install_hooks.dart --uninstall  # remove
//
// Uses `core.hooksPath`, so hook updates arrive with `git pull` and nothing
// is copied into .git/hooks.

const hooksPath = '.githooks';

/// Sets (or with [uninstall], unsets) `core.hooksPath` in the repo at [root].
/// Returns a process exit code.
int installHooks(
  Directory root, {
  bool uninstall = false,
  StringSink? out,
  StringSink? err,
}) {
  final o = out ?? stdout;
  final e = err ?? stderr;
  ProcessResult git(List<String> args) =>
      Process.runSync('git', ['-C', root.path, ...args]);

  final inside = git(['rev-parse', '--is-inside-work-tree']);
  if (inside.exitCode != 0 || (inside.stdout as String).trim() != 'true') {
    e.writeln(
      'Not a git work tree: ${root.path}. Clone the repo or run git init '
      'first.',
    );
    return 1;
  }
  if (uninstall) {
    final result = git(['config', '--unset', 'core.hooksPath']);
    // Exit code 5: the key was not set, which is already the goal.
    if (result.exitCode != 0 && result.exitCode != 5) {
      e.write(result.stderr);
      return 1;
    }
    o.writeln('Git hooks uninstalled (core.hooksPath unset).');
    return 0;
  }
  if (!Directory('${root.path}/$hooksPath').existsSync()) {
    e.writeln('$hooksPath/ is missing in ${root.path}; nothing to install.');
    return 1;
  }
  final result = git(['config', 'core.hooksPath', hooksPath]);
  if (result.exitCode != 0) {
    e.write(result.stderr);
    return 1;
  }
  o.writeln(
    'Git hooks installed: pre-commit (format, analyze, guards), '
    'commit-msg (Conventional Commits) and pre-push (flutter test). '
    'See docs/contributing.md.',
  );
  return 0;
}

void main(List<String> args) {
  exitCode = installHooks(
    Directory.current,
    uninstall: args.contains('--uninstall'),
  );
}
