import 'dart:io';

import 'imports.dart';
import 'plan.dart';

final _leftoverContent = RegExp(r'\{\{\w+\}\}');
final _leftoverPath = RegExp('__[A-Za-z]+__');

/// Replaces every `{{key}}` in [source] with its value.
String fillPlaceholders(String source, Map<String, String> values) {
  var result = source;
  for (final MapEntry(:key, :value) in values.entries) {
    result = result.replaceAll('{{$key}}', value);
  }
  return result;
}

/// Replaces every `__key__` path segment fragment with its value.
String fillPathPlaceholders(String path, Map<String, String> values) {
  var result = path;
  for (final MapEntry(:key, :value) in values.entries) {
    result = result.replaceAll('__${key}__', value);
  }
  return result;
}

/// Renders every `*.tmpl` file under [templateDir]: relative output path
/// (`/`-separated, `.tmpl` removed) → content. Dart outputs have their
/// imports sorted.
Map<String, String> renderTemplates(
  Directory templateDir,
  Map<String, String> values,
) {
  if (!templateDir.existsSync()) {
    throw GeneratorException('Missing templates: ${templateDir.path}');
  }
  final base = templateDir.absolute.path.replaceAll(r'\', '/');
  final rendered = <String, String>{};
  for (final file in templateDir.listSync(recursive: true).whereType<File>()) {
    final full = file.absolute.path.replaceAll(r'\', '/');
    if (!full.endsWith('.tmpl')) continue;
    final relative = full.substring(base.length + 1, full.length - 5);
    final path = fillPathPlaceholders(relative, values);
    if (_leftoverPath.hasMatch(path)) {
      throw GeneratorException('Unfilled placeholder in path $path');
    }
    final content = fillPlaceholders(file.readAsStringSync(), values);
    final leftover = _leftoverContent.firstMatch(content);
    if (leftover != null) {
      throw GeneratorException(
        'Unfilled placeholder ${leftover.group(0)} in $path',
      );
    }
    rendered[path] = path.endsWith('.dart')
        ? sortImportBlock(content)
        : content;
  }
  return rendered;
}
