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

/// Type names exported by material/widgets, flutter_riverpod, flutter_test or
/// this template's core, which a generated class of the same name would make
/// ambiguous.
const Set<String> clashingTypeNames = {
  'Notification',
  'Page',
  'Action',
  'Route',
  'Image',
  'Icon',
  'Card',
  'Tab',
  'Step',
  'Chip',
  'Badge',
  'Banner',
  'Color',
  'Animation',
  'Material',
  'Text',
  'Title',
  'Intent',
  'Result',
  'Success',
  'Failure',
  'AppException',
  'Provider',
  'Ref',
  'Override',
  'Widget',
  'State',
  'Key',
  'Form',
  'Table',
  'Theme',
  'Locale',
  'Navigator',
  'Router',
  'Element',
  'Listener',
  'Notifier',
};

void _rejectClash(String snake) {
  final type = pascalCase(snake);
  if (clashingTypeNames.contains(type)) {
    throw FormatException(
      '"$snake" generates a class named $type, which clashes with an '
      'existing Flutter/template type. Use a prefixed name such as '
      'app_$snake.',
    );
  }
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
  _rejectClash(plural);
  _rejectClash(singular);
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
    'singularCamel': camelCase(singular),
    'singularKebab': kebabCase(singular),
    'pluralSentence': sentenceCase(words(plural)),
  };
}

/// The catalog families, as `CatalogSection` names in declaration order
/// (`test/tool/generator_helpers_test.dart` keeps them in step).
const List<String> catalogFamilies = [
  'actions',
  'inputs',
  'selection',
  'surfaces',
  'navigation',
  'overlays',
  'feedback',
  'lists',
  'motion',
  'api',
];

Map<String, String> componentPlaceholders({
  required String package,
  required String name,
  String family = 'surfaces',
}) {
  validateName(name);
  _rejectClash(name);
  if (!catalogFamilies.contains(family)) {
    throw FormatException(
      'Unknown family "$family". Use one of: ${catalogFamilies.join(', ')}.',
    );
  }
  return {
    'package': package,
    'name': name,
    'Name': pascalCase(name),
    'nameCamel': camelCase(name),
    'family': family,
  };
}
