import 'dart:io';

import 'generator/database.dart';
import 'generator/names.dart';
import 'generator/plan.dart';
import 'generator/templates.dart';
import 'generator/wiring.dart';

export 'generator/plan.dart';

const usage =
    'Usage: dart run tool/generate.dart feature <plural> <singular> '
    '[--cached | --local] | component <name>';

/// Run after a database mode writes its files (docs/generators.md).
const databaseCommands = [
  ['dart', 'run', 'build_runner', 'build', '--delete-conflicting-outputs'],
  ['dart', 'run', 'drift_dev', 'make-migrations'],
  ['dart', 'run', 'build_runner', 'build', '--delete-conflicting-outputs'],
];

/// What a generated feature stores locally (docs/generators.md).
enum FeatureMode { plain, cached, local }

/// Parses the arguments after `feature`.
({String plural, String singular, FeatureMode mode}) parseFeatureArgs(
  List<String> args,
) => switch (args) {
  [final plural, final singular]
      when !plural.startsWith('-') && !singular.startsWith('-') =>
    (
      plural: plural,
      singular: singular,
      mode: FeatureMode.plain,
    ),
  [final plural, final singular, '--cached']
      when !plural.startsWith('-') && !singular.startsWith('-') =>
    (
      plural: plural,
      singular: singular,
      mode: FeatureMode.cached,
    ),
  [final plural, final singular, '--local']
      when !plural.startsWith('-') && !singular.startsWith('-') =>
    (
      plural: plural,
      singular: singular,
      mode: FeatureMode.local,
    ),
  _ => throw const FormatException(usage),
};

/// Base feature templates with the mode's overlay on top: an overlay file
/// replaces the base file at the same output path. `--local` drops the
/// sample repository and its test.
Map<String, String> renderFeatureTemplates(
  Directory templateRoot,
  Map<String, String> values,
  FeatureMode mode,
) {
  final base = renderTemplates(
    Directory('${templateRoot.path}/feature'),
    values,
  );
  if (mode == FeatureMode.plain) return base;
  final plural = values['plural'];
  final dropped = {
    if (mode == FeatureMode.local) ...{
      'lib/features/$plural/data/sample_${plural}_repository.dart',
      'test/features/$plural/${plural}_repository_test.dart',
    },
  };
  return {
    for (final MapEntry(:key, :value) in base.entries)
      if (!dropped.contains(key)) key: value,
    ...renderTemplates(
      Directory('${templateRoot.path}/feature_${mode.name}'),
      values,
    ),
  };
}

Directory _templateRoot(Directory root, Directory? templates) =>
    templates ?? Directory('${root.path}/tool/templates');

String _read(Directory root, String path) {
  final file = File('${root.path}/$path');
  if (!file.existsSync()) throw GeneratorException('Expected $path to exist.');
  return file.readAsStringSync();
}

/// The ARB files in `lib/l10n`, relative and sorted.
List<String> arbFiles(Directory root) {
  final dir = Directory('${root.path}/lib/l10n');
  final files = [
    if (dir.existsSync())
      for (final file in dir.listSync().whereType<File>())
        if (file.path.endsWith('.arb'))
          'lib/l10n/${file.uri.pathSegments.last}',
  ]..sort();
  if (files.isEmpty) {
    throw const GeneratorException('No ARB files in lib/l10n.');
  }
  return files;
}

/// A wired list slice: templates, route constant, GoRoute, import, ARB keys.
GenerationPlan generateFeature(
  Directory root,
  String plural,
  String singular, {
  Directory? templates,
  FeatureMode mode = FeatureMode.plain,
}) {
  final values = featurePlaceholders(
    package: packageName(root),
    plural: plural,
    singular: singular,
  );
  final camel = values['pluralCamel']!;
  final pascal = values['Plural']!;
  final kebab = values['pluralKebab']!;
  final pluralWords = values['pluralWords']!;

  if (Directory('${root.path}/lib/features/$plural').existsSync()) {
    throw GeneratorException('lib/features/$plural already exists.');
  }
  final created = renderFeatureTemplates(
    _templateRoot(root, templates),
    values,
    mode,
  );
  checkCreateTargets(root, created.keys);

  final singularPascal = values['Singular']!;
  final tables = switch (mode) {
    FeatureMode.plain => const <String>[],
    FeatureMode.cached => [
      '${singularPascal}Records',
      '${singularPascal}Lists',
      '${singularPascal}ListEntries',
    ],
    FeatureMode.local => ['${singularPascal}Records'],
  };
  final dao = '${pascal}Dao';
  if (mode != FeatureMode.plain) {
    checkDatabaseNames(root, [
      ...tables,
      for (final table in tables) _dataClassOf(table),
      dao,
    ]);
  }

  final routes = _read(root, routesFile);
  final router = _read(root, routerFile);
  final policies = _read(root, routePolicyFile);
  if (RegExp('static const ${RegExp.escape(camel)}\\b').hasMatch(routes) ||
      routes.contains("'/$kebab'") ||
      router.contains("'/$kebab'")) {
    throw GeneratorException(
      'A $camel route or the /$kebab path already exists.',
    );
  }
  final modified = <String, String>{
    routesFile: insertAtAnchor(
      routes,
      anchor: routeConstantsAnchor,
      file: routesFile,
      snippet:
          "static const $camel = '/$kebab';\n"
          "static const ${camel}Name = '$kebab';",
    ),
    routerFile: addImport(
      addImport(
        insertAtAnchor(
          router,
          anchor: routesAnchor,
          file: routerFile,
          snippet:
              'GoRoute(\n'
              '  path: Routes.$camel,\n'
              '  name: Routes.${camel}Name,\n'
              '  builder: (_, state) => ${pascal}Screen(\n'
              '    query: ${pascal}Query.codec.decode(\n'
              '      state.uri.queryParameters,\n'
              '    ),\n'
              '  ),\n'
              '),',
        ),
        "import 'package:${values['package']}/features/$plural/presentation/${plural}_screen.dart';",
      ),
      "import 'package:${values['package']}/features/$plural/domain/${plural}_query.dart';",
    ),
    routePolicyFile: insertAtAnchor(
      policies,
      anchor: routePoliciesAnchor,
      file: routePolicyFile,
      snippet: 'RoutePolicy(Routes.$camel),',
    ),
  };

  if (mode != FeatureMode.plain) {
    final tablesFile = mode == FeatureMode.cached
        ? '${plural}_tables.dart'
        : '${plural}_table.dart';
    final local = 'package:${values['package']}/features/$plural/data/local';
    modified[appDatabaseFile] = addDatabaseFeature(
      _read(root, appDatabaseFile),
      file: appDatabaseFile,
      imports: [
        "import '$local/$tablesFile';",
        "import '$local/${plural}_dao.dart';",
      ],
      tables: tables,
      dao: dao,
    );
  }

  final entries = {
    '${camel}Title': sentenceCase(pluralWords),
    '${camel}Empty': 'No $pluralWords yet',
    '${camel}Search': 'Search $pluralWords',
    '${camel}More': 'Load more',
  };
  final arbs = arbFiles(root);
  for (final arb in arbs) {
    modified[arb] = insertArbEntries(_read(root, arb), entries, file: arb);
  }

  final navTip =
      'Optional bottom-nav tab: move the GoRoute into a new StatefulShellBranch '
      'in $routerFile and add AppBottomNavItem(icon: AppIcons.<icon>, '
      'label: l10n.${camel}Title) to lib/app/shell/main_shell.dart '
      '(docs/generators.md).';
  final apiTip = mode == FeatureMode.cached
      ? 'Replace Sample${pascal}Repository (the remote in '
            '${camel}RepositoryProvider) with a BaseApi-backed repository; '
            'the cache keeps working (docs/local-persistence.md).'
      : 'Replace Sample${pascal}Repository with a BaseApi-backed repository '
            '(see lib/features/items/data/item_repository_impl.dart).';
  final authTip =
      'With auth enabled, /$kebab is public like the Items list; to protect it, give its entry in '
      'lib/app/router/route_policy.dart a permission or signedIn: true.';
  final untranslated = arbs.where((arb) => !arb.endsWith('_en.arb')).join(', ');
  return GenerationPlan(
    created: created,
    modified: modified,
    nextSteps: [
      if (untranslated.isNotEmpty)
        'Translate ${entries.keys.join(', ')} in $untranslated (they contain English).',
      'Link to the screen: context.pushNamed(Routes.${camel}Name)',
      navTip,
      apiTip,
      authTip,
    ],
    commands: mode == FeatureMode.plain ? const [] : databaseCommands,
  );
}

/// Drift's default data class name: `PriceListRecords` becomes
/// `PriceListRecord`, `PriceListListEntries` becomes `PriceListListEntry`.
String _dataClassOf(String table) => table.endsWith('Entries')
    ? '${table.substring(0, table.length - 7)}Entry'
    : table.substring(0, table.length - 1);

/// A shared widget wrapping AppCard. Edits no existing file.
GenerationPlan generateComponent(
  Directory root,
  String name, {
  Directory? templates,
}) {
  final values = componentPlaceholders(package: packageName(root), name: name);
  final created = renderTemplates(
    Directory('${_templateRoot(root, templates).path}/component'),
    values,
  );
  checkCreateTargets(root, created.keys);
  const catalogTip =
      'If it is reusable, add it to the catalog (lib/catalog) and '
      'docs/component-inventory.md.';
  return GenerationPlan(
    created: created,
    modified: const {},
    nextSteps: [
      'Give ${values['Name']} its real API; pass localized content from features.',
      catalogTip,
    ],
  );
}

Future<void> main(List<String> args) async {
  final root = Directory.current;
  final GenerationPlan plan;
  try {
    plan = switch (args) {
      ['feature', ...final rest] => () {
        final parsed = parseFeatureArgs(rest);
        return generateFeature(
          root,
          parsed.plural,
          parsed.singular,
          mode: parsed.mode,
        );
      }(),
      ['component', final name] => generateComponent(root, name),
      _ => throw const FormatException(usage),
    };
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 64;
    return;
  } on GeneratorException catch (error) {
    stderr.writeln('Nothing was written: ${error.message}');
    exitCode = 1;
    return;
  }

  writePlan(root, plan);
  for (final path in plan.created.keys) {
    stdout.writeln('created   $path');
  }
  for (final path in plan.modified.keys) {
    stdout.writeln('modified  $path');
  }
  var ok = true;
  for (final (index, command) in plan.commands.indexed) {
    stdout.writeln('> ${command.join(' ')}');
    final outcome = await _run(command.first, command.sublist(1));
    if (outcome == _Outcome.ok) continue;
    ok = outcome == _Outcome.missing && ok;
    stdout.writeln(
      '\nRun these yourself, in order:',
    );
    for (final rest in plan.commands.skip(index)) {
      stdout.writeln('  ${rest.join(' ')}');
    }
    stdout.writeln(
      'To undo the generation instead, revert the files listed above with git.',
    );
    break;
  }
  final format = await _run('dart', ['format', ...plan.dartFiles]);
  if (format == _Outcome.missing) {
    stdout.writeln('Run it yourself: dart format ${plan.dartFiles.join(' ')}');
  }
  ok = format != _Outcome.failed && ok;
  if (plan.modified.keys.any((path) => path.endsWith('.arb'))) {
    final l10n = await _run('flutter', ['gen-l10n']);
    if (l10n == _Outcome.missing) {
      stdout.writeln('Run it yourself: flutter gen-l10n');
    }
    ok = l10n != _Outcome.failed && ok;
  }
  stdout.writeln('\nNext steps:');
  for (final (index, step) in plan.nextSteps.indexed) {
    stdout.writeln('${index + 1}. $step');
  }
  if (!ok) exitCode = 1;
}

/// Whether a shell run means "command not found": 127 from POSIX shells, or
/// the cmd.exe message (cmd.exe /c exits 1 for an unknown command on Windows).
bool isCommandNotFound(int exitCode, String stderr) =>
    exitCode == 127 ||
    (exitCode != 0 &&
        stderr.contains(
          'is not recognized as an internal or external command',
        ));

enum _Outcome { ok, missing, failed }

/// Runs a follow-up command.
Future<_Outcome> _run(String executable, List<String> arguments) async {
  final command = [executable, ...arguments].join(' ');
  final ProcessResult result;
  try {
    result = await Process.run(executable, arguments, runInShell: true);
  } on ProcessException {
    stdout.writeln('Could not start $executable.');
    return _Outcome.missing;
  }
  if (isCommandNotFound(result.exitCode, '${result.stderr}')) {
    stdout.writeln('$executable is not on PATH.');
    return _Outcome.missing;
  }
  if (result.exitCode != 0) {
    stderr
      ..writeln('"$command" failed; the generated files were already written.')
      ..write(result.stdout)
      ..write(result.stderr);
    return _Outcome.failed;
  }
  return _Outcome.ok;
}
