import 'dart:io';

// Proves the generators end to end: copies the project to a temp directory,
// generates a plain, a `--cached` and a `--local` feature and a component
// there, then runs format, analyze, the
// guards and the full test suite. The working tree is never touched.
// Pass `--keep` to leave the temp copy for inspection.

const _skippedDirectories = {
  '.dart_tool',
  '.git',
  '.gradle',
  '.idea',
  'build',
  'coverage',
  'Pods',
};

const _steps = [
  ['flutter', 'pub', 'get'],
  [
    'dart',
    'run',
    'tool/generate.dart',
    'feature',
    'purchase_orders',
    'purchase_order',
  ],
  [
    'dart',
    'run',
    'tool/generate.dart',
    'feature',
    'price_lists',
    'price_list',
    '--cached',
  ],
  [
    'dart',
    'run',
    'tool/generate.dart',
    'feature',
    'field_notes',
    'field_note',
    '--local',
  ],
  ['dart', 'run', 'tool/generate.dart', 'component', 'status_pill'],
  ['dart', 'format', '--output=none', '--set-exit-if-changed', 'lib', 'test'],
  ['flutter', 'analyze', '--fatal-infos', '--fatal-warnings'],
  ['dart', 'run', 'tool/check_architecture.dart'],
  ['dart', 'run', 'tool/check_design_tokens.dart'],
  ['flutter', 'test'],
];

/// Copies [from] into [to], skipping [_skippedDirectories] and symlinks.
void copyProject(Directory from, Directory to) {
  for (final entity in from.listSync(followLinks: false)) {
    final name = entity.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    final target = '${to.path}${Platform.pathSeparator}$name';
    if (entity is Directory) {
      if (_skippedDirectories.contains(name)) continue;
      copyProject(entity, Directory(target)..createSync());
    } else if (entity is File) {
      entity.copySync(target);
    }
  }
}

Future<void> main(List<String> args) async {
  final keep = args.contains('--keep');
  final temp = Directory.systemTemp.createTempSync('bedrock-verify-');
  stdout.writeln('Copying the project to ${temp.path}');
  copyProject(Directory.current, temp);

  String? failed;
  for (final step in _steps) {
    final command = step.join(' ');
    stdout.writeln('\n> $command');
    final process = await Process.start(
      step.first,
      step.sublist(1),
      workingDirectory: temp.path,
      runInShell: true,
      mode: ProcessStartMode.inheritStdio,
    );
    if (await process.exitCode != 0) {
      failed = command;
      break;
    }
  }

  if (keep) {
    stdout.writeln('\nKept ${temp.path}');
  } else {
    try {
      temp.deleteSync(recursive: true);
    } on FileSystemException catch (error) {
      stderr.writeln('Could not delete ${temp.path}: ${error.message}');
    }
  }
  if (failed != null) {
    stderr.writeln('\nGenerator verification FAILED at: $failed');
    exitCode = 1;
  } else {
    stdout.writeln('\nGenerators verified: generated code passes every check.');
  }
}
