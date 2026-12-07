/// Bases that make a class a widget. Extend the set when a shared widget
/// extends another Flutter widget class.
const Set<String> widgetBases = {
  'StatelessWidget',
  'StatefulWidget',
  'ConsumerWidget',
  'ConsumerStatefulWidget',
  'InheritedWidget',
  'InheritedNotifier',
  'InheritedModel',
};

/// Bases known not to be widgets.
const Set<String> nonWidgetBases = {
  'ThemeExtension',
  'DataTableSource',
  'ChangeNotifier',
};

final _declaration = RegExp(
  r'^(?:(?:abstract|base|final|sealed|interface|mixin)\s+)*class\s+'
  r'([A-Za-z_]\w*)\s*(?:<(?:[^<>]|<[^<>]*>)*>)?\s*'
  r'(?:extends\s+([A-Za-z_$][\w$]*))?',
  multiLine: true,
);

class SharedWidgetScan {
  const SharedWidgetScan(this.widgets, this.problems);

  /// Public widget class names.
  final Set<String> widgets;

  /// Public `App*` classes whose base cannot be classified.
  final List<String> problems;
}

/// Finds the public widget classes in [sources] (path → Dart source).
SharedWidgetScan scanSharedWidgets(Map<String, String> sources) {
  final bases = <String, String?>{};
  final paths = <String, String>{};
  for (final MapEntry(key: path, value: source) in sources.entries) {
    for (final match in _declaration.allMatches(source)) {
      bases[match.group(1)!] = match.group(2);
      paths[match.group(1)!] = path;
    }
  }
  final widgets = <String>{};
  var grew = true;
  while (grew) {
    grew = false;
    for (final MapEntry(key: name, value: base) in bases.entries) {
      if (base == null || widgets.contains(name)) continue;
      if (widgetBases.contains(base) || widgets.contains(base)) {
        widgets.add(name);
        grew = true;
      }
    }
  }
  final problems = <String>[
    for (final MapEntry(key: name, value: base) in bases.entries)
      if (name.startsWith('App') &&
          base != null &&
          !widgets.contains(name) &&
          !nonWidgetBases.contains(base) &&
          !bases.containsKey(base) &&
          !base.startsWith('_'))
        // One message wrapped over two lines, not two list items.
        // ignore: no_adjacent_strings_in_list
        '${paths[name]}: $name extends $base, which the story guard cannot '
            'classify. Add $base to widgetBases or nonWidgetBases in '
            'test/catalog/story_coverage.dart.',
  ];
  return SharedWidgetScan({
    for (final name in widgets)
      if (!name.startsWith('_')) name,
  }, problems);
}

String _snake(String pascal) => pascal
    .replaceAllMapped(RegExp('(?<=[a-z0-9])([A-Z])'), (m) => '_${m[1]}')
    .toLowerCase();

/// What is wrong with how [stories] and [exemptions] cover [sharedWidgets].
/// Names are class names without type arguments.
List<String> storyCoverageProblems({
  required Set<String> sharedWidgets,
  required List<({String type, List<String> covers})> stories,
  required Map<String, String> exemptions,
}) {
  final problems = <String>[];
  final counted = <String, int>{};
  for (final story in stories) {
    for (final type in [story.type, ...story.covers]) {
      counted[type] = (counted[type] ?? 0) + 1;
    }
  }
  for (final MapEntry(key: type, value: count) in counted.entries) {
    if (count > 1) problems.add('$type is covered more than once.');
    if (!sharedWidgets.contains(type)) {
      problems.add(
        '$type has a story but is not a widget in lib/shared/widgets; '
        'feature compositions belong in their feature.',
      );
    }
  }
  for (final MapEntry(key: type, value: reason) in exemptions.entries) {
    if (reason.trim().isEmpty) {
      problems.add('$type is exempt without a reason.');
    }
    if (counted.containsKey(type)) {
      problems.add(
        '$type is exempt but also has a story; delete the exemption.',
      );
    }
  }
  for (final widget in sharedWidgets.toList()..sort()) {
    if (counted.containsKey(widget) || exemptions.containsKey(widget)) continue;
    problems.add(
      '$widget has no story. Add lib/catalog/stories/<family>/'
      '${_snake(widget)}_story.dart and register it, list it in a related '
      "story's covers, or exempt it in test/catalog/story_exemptions.dart "
      'with a reason.',
    );
  }
  return problems;
}
