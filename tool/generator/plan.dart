import 'dart:io';

/// A generator refusal. Nothing has been written when this is thrown.
class GeneratorException implements Exception {
  const GeneratorException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Everything one generator run writes, computed before touching the disk.
class GenerationPlan {
  const GenerationPlan({
    required this.created,
    required this.modified,
    required this.nextSteps,
    this.commands = const [],
  });

  /// New files: relative path → content.
  final Map<String, String> created;

  /// Existing files to overwrite: relative path → full new content.
  final Map<String, String> modified;

  /// Follow-up instructions printed after writing.
  final List<String> nextSteps;

  /// Commands run after writing, in order, before `dart format` (for
  /// example build_runner). A failure stops the rest.
  final List<List<String>> commands;

  /// Every Dart file this plan writes, sorted, for `dart format`.
  List<String> get dartFiles => [
    ...created.keys,
    ...modified.keys,
  ].where((path) => path.endsWith('.dart')).toList()..sort();
}

/// Throws [GeneratorException] when a new file would overwrite something or
/// be written through a symlink.
void checkCreateTargets(Directory root, Iterable<String> paths) {
  for (final path in paths) {
    if (FileSystemEntity.typeSync('${root.path}/$path', followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw GeneratorException('Refusing to overwrite $path.');
    }
    var parent = File('${root.path}/$path').parent;
    while (parent.path.length > root.path.length) {
      if (FileSystemEntity.isLinkSync(parent.path)) {
        throw GeneratorException('Refusing to write through a link: $path.');
      }
      parent = parent.parent;
    }
  }
}

void writePlan(Directory root, GenerationPlan plan) {
  for (final entry in {...plan.created, ...plan.modified}.entries) {
    File('${root.path}/${entry.key}')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(entry.value);
  }
}
