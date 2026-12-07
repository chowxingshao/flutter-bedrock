import 'dart:io';

import 'generator/database.dart';
import 'generator/names.dart';
import 'generator/plan.dart';
import 'generator/templates.dart';
import 'generator/wiring.dart';

export 'generator/plan.dart';

const usage =
    'Usage: dart run tool/generate.dart feature <plural> <singular> '
    '[--cached | --local] | component <name> [--family <family>]';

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
      singularPascal,
      ...tables,
      for (final table in tables) _dataClassOf(table),
      dao,
    ]);
  }

  final routes = _read(root, routesFile);
  final router = _read(root, routerFile);
  final policies = _read(root, routePolicyFile);
  final singularCamel = values['singularCamel']!;
  final singularKebab = values['singularKebab']!;
  final singularWords = values['singularWords']!;
  final isLocal = mode == FeatureMode.local;
  if (RegExp('static const ${RegExp.escape(camel)}\\b').hasMatch(routes) ||
      routes.contains("'/$kebab'") ||
      router.contains("'/$kebab'") ||
      (isLocal &&
          RegExp(
            'static const ${RegExp.escape(singularCamel)}(New|Edit)\\b',
          ).hasMatch(routes))) {
    throw GeneratorException(
      'A $camel route or the /$kebab path already exists.',
    );
  }
  // Snippets that follow the list route's, newline-separated; empty unless
  // the mode adds routes.
  final localRouteConstants = isLocal
      ? "static const ${singularCamel}New = '/$kebab/new';\n"
            "static const ${singularCamel}NewName = '$singularKebab-new';\n"
            "static const ${singularCamel}Edit = '/$kebab/:id/edit';\n"
            "static const ${singularCamel}EditName = '$singularKebab-edit';\n"
            'static String ${singularCamel}EditPath(String id) =>\n'
            "    '/$kebab/\${Uri.encodeComponent(id)}/edit';"
      : '';
  final localGoRoutes = isLocal
      ? 'GoRoute(\n'
            '  path: Routes.${singularCamel}New,\n'
            '  name: Routes.${singularCamel}NewName,\n'
            '  builder: (_, _) => const ${singularPascal}FormScreen(),\n'
            '),\n'
            'GoRoute(\n'
            '  path: Routes.${singularCamel}Edit,\n'
            '  name: Routes.${singularCamel}EditName,\n'
            '  builder: (_, state) =>\n'
            "      ${singularPascal}EditRoute(id: state.pathParameters['id']!),\n"
            '),'
      : '';
  final localPolicies = isLocal
      ? 'RoutePolicy(Routes.${singularCamel}New),\n'
            'RoutePolicy(Routes.${singularCamel}Edit),'
      : '';
  String withLocal(String snippet, String extra) =>
      extra.isEmpty ? snippet : '$snippet\n$extra';
  final modified = <String, String>{
    routesFile: insertAtAnchor(
      routes,
      anchor: routeConstantsAnchor,
      file: routesFile,
      snippet: withLocal(
        "static const $camel = '/$kebab';\n"
        "static const ${camel}Name = '$kebab';",
        localRouteConstants,
      ),
    ),
    routerFile: addImport(
      addImport(
        addImport(
          insertAtAnchor(
            router,
            anchor: routesAnchor,
            file: routerFile,
            snippet: withLocal(
              'GoRoute(\n'
              '  path: Routes.$camel,\n'
              '  name: Routes.${camel}Name,\n'
              '  builder: (_, state) => ${pascal}Screen(\n'
              '    query: ${pascal}Query.codec.decode(\n'
              '      state.uri.queryParameters,\n'
              '    ),\n'
              '  ),\n'
              '),',
              localGoRoutes,
            ),
          ),
          "import 'package:${values['package']}/features/$plural/presentation/${plural}_screen.dart';",
        ),
        "import 'package:${values['package']}/features/$plural/domain/${plural}_query.dart';",
      ),
      isLocal
          ? "import 'package:${values['package']}/features/$plural/presentation/${singular}_form_screen.dart';"
          : "import 'package:${values['package']}/features/$plural/presentation/${plural}_screen.dart';",
    ),
    routePolicyFile: insertAtAnchor(
      policies,
      anchor: routePoliciesAnchor,
      file: routePolicyFile,
      snippet: withLocal('RoutePolicy(Routes.$camel),', localPolicies),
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
    if (isLocal) ...{
      '${camel}New': 'New $singularWords',
      '${camel}Edit': 'Edit $singularWords',
      '${camel}Name': 'Name',
      '${camel}NameInvalid': 'Enter a name of 1 to 120 characters',
      '${camel}Save': 'Save',
      '${camel}Delete': 'Delete $singularWords',
      '${camel}DeleteConfirm':
          'Delete this $singularWords? It is stored only on this device and '
          'cannot be recovered.',
      '${camel}Add': 'Add $singularWords',
      '${camel}Unavailable':
          '${sentenceCase(pluralWords)} are not available in this build',
    },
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
  final cacheTip =
      'Replace Sample${pascal}Repository (the remote in '
      '${camel}RepositoryProvider) with a BaseApi-backed repository; '
      'the cache keeps working (docs/local-persistence.md).';
  final databaseTip =
      'Set ENABLE_DATABASE=true in every .env that ships $pluralWords (it is '
      'off in .env.prod and .env.example); with it off the screen shows '
      '${camel}Unavailable.';
  const wipeTip =
      'Rows live only on this device and are wiped when a session ends '
      '(sign-out or expiry); see docs/local-persistence.md.';
  final sampleTip =
      'Replace Sample${pascal}Repository with a BaseApi-backed repository '
      '(see lib/features/items/data/item_repository_impl.dart).';
  final apiTips = switch (mode) {
    FeatureMode.cached => [cacheTip],
    FeatureMode.local => [databaseTip, wipeTip],
    FeatureMode.plain => [sampleTip],
  };
  final authTip = isLocal
      ? 'With auth enabled, /$kebab, /$kebab/new and /$kebab/:id/edit are '
            'public; to protect them, give their entries in '
            'lib/app/router/route_policy.dart a permission or signedIn: true.'
      : 'With auth enabled, /$kebab is public like the Items list; to protect it, give its entry in '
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
      ...apiTips,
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

/// `component <name> [--family <family>]`.
({String name, String family}) parseComponentArgs(List<String> args) =>
    switch (args) {
      [final name] => (name: name, family: 'surfaces'),
      [final name, '--family', final family] => (name: name, family: family),
      _ => throw const FormatException(usage),
    };

/// A shared widget wrapping AppCard, its catalog story (registered in
/// [storyRegistryFile]) and a starter widget test.
GenerationPlan generateComponent(
  Directory root,
  String name, {
  String family = 'surfaces',
  Directory? templates,
}) {
  final values = componentPlaceholders(
    package: packageName(root),
    name: name,
    family: family,
  );
  final created = renderTemplates(
    Directory('${_templateRoot(root, templates).path}/component'),
    values,
  );
  checkCreateTargets(root, created.keys);
  final registry = addImport(
    insertAtAnchor(
      _read(root, storyRegistryFile),
      anchor: catalogStoriesAnchor,
      file: storyRegistryFile,
      snippet: '${values['nameCamel']}Story,',
    ),
    "import 'package:${values['package']}/catalog/stories/$family/"
    "${name}_story.dart';",
  );
  final storyPath = 'lib/catalog/stories/$family/${name}_story.dart';
  final testPath = 'test/shared/widgets/${name}_test.dart';
  return GenerationPlan(
    created: created,
    modified: {storyRegistryFile: registry},
    nextSteps: [
      'Give ${values['Name']} its real API; pass localized content from features.',
      'Fill in its story states in $storyPath (docs/component-catalog.md).',
      'Replace the starter test in $testPath with behavior tests.',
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
      ['component', ...final rest] => () {
        final parsed = parseComponentArgs(rest);
        return generateComponent(root, parsed.name, family: parsed.family);
      }(),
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
  // Only database modes have commands; a missing or failed one leaves code
  // that does not compile, so it is a failure (plain and component: none).
  var ok = await runDatabaseCommands(plan.commands);
  final format = await _run('dart', ['format', ...plan.dartFiles]);
  if (format == CommandOutcome.missing) {
    stdout.writeln('Run it yourself: dart format ${plan.dartFiles.join(' ')}');
  }
  ok = format != CommandOutcome.failed && ok;
  if (plan.modified.keys.any((path) => path.endsWith('.arb'))) {
    final l10n = await _run('flutter', ['gen-l10n']);
    if (l10n == CommandOutcome.missing) {
      stdout.writeln('Run it yourself: flutter gen-l10n');
    }
    ok = l10n != CommandOutcome.failed && ok;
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

enum CommandOutcome { ok, missing, failed }

/// Runs a follow-up command.
typedef CommandRunner =
    Future<CommandOutcome> Function(String executable, List<String> arguments);

/// What to tell the user when a database command did not finish: the
/// commands may already have written codegen files.
const databaseUndoNote =
    'The commands may also have written generated files. Check git status: '
    'git restore the modified ones and delete the new ones (git clean), '
    'including drift_schemas/app_database/drift_schema_vN.json, '
    'test/drift/app_database/generated/schema_vN.dart, the regenerated '
    'schema.dart, app_database.steps.dart and any *.g.dart.';

/// Runs the database [commands] in order and stops at the first one that is
/// missing or fails, printing what to do. Returns whether all succeeded.
Future<bool> runDatabaseCommands(
  List<List<String>> commands, {
  CommandRunner run = _run,
  StringSink? out,
}) async {
  final sink = out ?? stdout;
  for (final (index, command) in commands.indexed) {
    sink.writeln('> ${command.join(' ')}');
    final outcome = await run(command.first, command.sublist(1));
    if (outcome == CommandOutcome.ok) continue;
    sink.writeln('\nRun these yourself, in order:');
    for (final rest in commands.skip(index)) {
      sink.writeln('  ${rest.join(' ')}');
    }
    sink
      ..writeln(
        'To undo the generation instead, revert the files listed above with git.',
      )
      ..writeln(databaseUndoNote);
    return false;
  }
  return true;
}

Future<CommandOutcome> _run(String executable, List<String> arguments) async {
  final command = [executable, ...arguments].join(' ');
  final ProcessResult result;
  try {
    result = await Process.run(executable, arguments, runInShell: true);
  } on ProcessException {
    stdout.writeln('Could not start $executable.');
    return CommandOutcome.missing;
  }
  if (isCommandNotFound(result.exitCode, '${result.stderr}')) {
    stdout.writeln('$executable is not on PATH.');
    return CommandOutcome.missing;
  }
  if (result.exitCode != 0) {
    stderr
      ..writeln('"$command" failed; the generated files were already written.')
      ..write(result.stdout)
      ..write(result.stderr);
    return CommandOutcome.failed;
  }
  return CommandOutcome.ok;
}
