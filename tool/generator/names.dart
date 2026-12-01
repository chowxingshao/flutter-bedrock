import 'dart:io';

import '../name_validation.dart';

final _snakeCase = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');

/// Throws [FormatException] unless [value] is a usable lower_snake_case name.
void validateName(String value) {
  if (!_snakeCase.hasMatch(value) || reservedNames.contains(value)) {
    throw FormatException(
      '"$value" must be lower_snake_case and not a reserved word.',
    );
  }
}

String pascalCase(String snake) => snake
    .split('_')
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join();

String camelCase(String snake) {
  final pascal = pascalCase(snake);
  return '${pascal[0].toLowerCase()}${pascal.substring(1)}';
}

String kebabCase(String snake) => snake.replaceAll('_', '-');

String words(String snake) => snake.replaceAll('_', ' ');

String sentenceCase(String text) =>
    '${text[0].toUpperCase()}${text.substring(1)}';

/// The `name:` from `root/pubspec.yaml`.
String packageName(Directory root) {
  final match = RegExp(
    r'^name:\s*(\w+)',
    multiLine: true,
  ).firstMatch(File('${root.path}/pubspec.yaml').readAsStringSync());
  if (match == null) throw const FormatException('pubspec.yaml has no name.');
  return match.group(1)!;
}

Map<String, String> featurePlaceholders({
  required String package,
  required String plural,
  required String singular,
}) {
  validateName(plural);
  validateName(singular);
  if (plural == singular) {
    throw const FormatException('<plural> and <singular> must differ.');
  }
  return {
    'package': package,
    'plural': plural,
    'singular': singular,
    'Plural': pascalCase(plural),
    'Singular': pascalCase(singular),
    'pluralCamel': camelCase(plural),
    'pluralKebab': kebabCase(plural),
    'pluralWords': words(plural),
    'singularWords': words(singular),
  };
}

Map<String, String> componentPlaceholders({
  required String package,
  required String name,
}) {
  validateName(name);
  return {'package': package, 'name': name, 'Name': pascalCase(name)};
}
