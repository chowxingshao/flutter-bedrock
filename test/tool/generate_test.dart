import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generate.dart';
import '../../tool/generator/database.dart';
import '../../tool/generator/wiring.dart';

final templates = Directory('tool/templates');
final List<String> arbs = arbFiles(Directory.current);

/// A temp project with package `my_app` holding copies of the real files the
/// generator edits.
Directory fakeProject({bool crlf = false}) {
  final root = Directory.systemTemp.createTempSync('bedrock-generate-test-');
  addTearDown(() => root.deleteSync(recursive: true));
  File('${root.path}/pubspec.yaml').writeAsStringSync('name: my_app\n');
  for (final path in [
    routesFile,
    routerFile,
    routePolicyFile,
    appDatabaseFile,
    storyRegistryFile,
    ...arbs,
  ]) {
    var content = File(path).readAsStringSync().replaceAll('\r\n', '\n');
    if (crlf) content = content.replaceAll('\n', '\r\n');
    File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }
  return root;
}

Map<String, String> snapshot(Directory root) => {
  for (final file in root.listSync(recursive: true).whereType<File>())
    file.path: file.readAsStringSync(),
};

void editFile(Directory root, String path, String Function(String) edit) {
  final file = File('${root.path}/$path');
  file.writeAsStringSync(edit(file.readAsStringSync()));
}

void expectRefusal(Directory root, void Function() generate) {
  final before = snapshot(root);
  expect(generate, throwsA(isA<GeneratorException>()));
  expect(snapshot(root), before);
}

void main() {
  group('parseFeatureArgs', () {
    test('accepts names with an optional single mode flag', () {
      expect(parseFeatureArgs(['a_items', 'a_item']).mode, FeatureMode.plain);
      expect(
        parseFeatureArgs(['a_items', 'a_item', '--cached']).mode,
        FeatureMode.cached,
      );
      expect(
        parseFeatureArgs(['a_items', 'a_item', '--local']).mode,
        FeatureMode.local,
      );
    });

    test('refuses both flags, unknown flags and wrong counts', () {
      for (final args in [
        ['a_items', 'a_item', '--cached', '--local'],
        ['a_items', 'a_item', '--offline'],
        ['a_items'],
        ['a_items', 'a_item', 'extra'],
      ]) {
        expect(() => parseFeatureArgs(args), throwsFormatException);
      }
    });
  });

  test('plain feature edits no database file and runs no commands', () {
    final plan = generateFeature(
      fakeProject(),
      'bedrock_probe_orders',
      'bedrock_probe_order',
      templates: templates,
    );
    expect(plan.modified.containsKey(appDatabaseFile), isFalse);
    expect(plan.commands, isEmpty);
  });

  test('an overlay file replaces the base file at the same path', () {
    final root = Directory.systemTemp.createTempSync('bedrock-overlay-');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/feature/a/__plural__.txt.tmpl')
      ..createSync(recursive: true)
      ..writeAsStringSync('base {{plural}}');
    File('${root.path}/feature/a/keep.txt.tmpl')
      ..createSync(recursive: true)
      ..writeAsStringSync('keep');
    File('${root.path}/feature_cached/a/__plural__.txt.tmpl')
      ..createSync(recursive: true)
      ..writeAsStringSync('cached {{plural}}');
    final rendered = renderFeatureTemplates(root, {
      'plural': 'notes',
    }, FeatureMode.cached);
    expect(rendered, {'a/notes.txt': 'cached notes', 'a/keep.txt': 'keep'});
  });

  test('feature renders every template with the package and no placeholders', () {
    final plan = generateFeature(
      fakeProject(),
      'bedrock_probe_orders',
      'bedrock_probe_order',
      templates: templates,
    );
    expect(plan.created.keys.toSet(), {
      'lib/features/bedrock_probe_orders/domain/bedrock_probe_order.dart',
      'lib/features/bedrock_probe_orders/domain/bedrock_probe_orders_query.dart',
      'lib/features/bedrock_probe_orders/domain/bedrock_probe_orders_repository.dart',
      'lib/features/bedrock_probe_orders/data/sample_bedrock_probe_orders_repository.dart',
      'lib/features/bedrock_probe_orders/presentation/bedrock_probe_orders_controller.dart',
      'lib/features/bedrock_probe_orders/presentation/bedrock_probe_orders_screen.dart',
      'test/features/bedrock_probe_orders/bedrock_probe_orders_repository_test.dart',
      'test/features/bedrock_probe_orders/bedrock_probe_orders_screen_test.dart',
    });
    final all = plan.created.values.join('\n');
    expect(plan.created.keys, isNot(contains(contains('/local/'))));
    expect(all, isNot(contains('{{')));
    expect(all, contains('package:my_app/'));
    expect(all, isNot(contains('package:flutter_bedrock')));
    expect(RegExp(r'(?<!App)ListTile\(').hasMatch(all), isFalse);
  });

  test('feature wires route constants, GoRoute, import and ARB keys', () {
    final plan = generateFeature(
      fakeProject(),
      'bedrock_probe_orders',
      'bedrock_probe_order',
      templates: templates,
    );
    final routes = plan.modified[routesFile]!;
    expect(
      routes,
      contains("static const bedrockProbeOrders = '/bedrock-probe-orders';"),
    );
    expect(
      routes,
      contains("static const bedrockProbeOrdersName = 'bedrock-probe-orders';"),
    );
    expect(
      routes.indexOf('bedrockProbeOrdersName'),
      lessThan(routes.indexOf(routeConstantsAnchor)),
    );

    final router = plan.modified[routerFile]!;
    expect(router, contains('path: Routes.bedrockProbeOrders,'));
    expect(
      router,
      contains('builder: (_, state) => BedrockProbeOrdersScreen('),
    );
    expect(router, contains('query: BedrockProbeOrdersQuery.codec.decode('));
    expect(router, contains('state.uri.queryParameters,'));
    expect(
      router,
      contains(
        "import 'package:my_app/features/bedrock_probe_orders/domain/bedrock_probe_orders_query.dart';",
      ),
    );
    expect(
      router,
      contains(
        "import 'package:my_app/features/bedrock_probe_orders/presentation/bedrock_probe_orders_screen.dart';",
      ),
    );
    final packageImports = router
        .split('\n')
        .where((line) => line.startsWith("import 'package:"))
        .toList();
    expect(packageImports, [...packageImports]..sort());

    final keySets = <Set<String>>[];
    for (final arb in arbs) {
      final decoded = jsonDecode(plan.modified[arb]!) as Map<String, dynamic>;
      expect(decoded['bedrockProbeOrdersTitle'], 'Bedrock probe orders');
      expect(decoded['bedrockProbeOrdersEmpty'], 'No bedrock probe orders yet');
      expect(
        decoded['bedrockProbeOrdersSearch'],
        'Search bedrock probe orders',
      );
      expect(decoded['bedrockProbeOrdersMore'], 'Load more');
      keySets.add(decoded.keys.where((key) => !key.startsWith('@')).toSet());
    }
    expect(keySets[1], keySets[0]);
    expect(keySets[2], keySets[0]);
    expect(plan.nextSteps.first, contains('app_ms.arb'));
    expect(
      plan.nextSteps,
      contains(contains('context.pushNamed(Routes.bedrockProbeOrdersName)')),
    );
  });

  test('feature registers a public, returnable route policy', () {
    final plan = generateFeature(
      fakeProject(),
      'bedrock_probe_orders',
      'bedrock_probe_order',
      templates: templates,
    );
    final policies = plan.modified[routePolicyFile]!;
    expect(policies, contains('RoutePolicy(Routes.bedrockProbeOrders),'));
    expect(
      policies.indexOf('RoutePolicy(Routes.bedrockProbeOrders)'),
      lessThan(policies.indexOf(routePoliciesAnchor)),
    );
  });

  test('generated code uses the paged list standard', () {
    final plan = generateFeature(
      fakeProject(),
      'bedrock_probe_orders',
      'bedrock_probe_order',
      templates: templates,
    );
    final controller = plan
        .created['lib/features/bedrock_probe_orders/presentation/bedrock_probe_orders_controller.dart']!;
    expect(controller, contains('extends PagedListController<'));
    expect(controller, contains('AsyncNotifierProvider.autoDispose'));
    final screen = plan
        .created['lib/features/bedrock_probe_orders/presentation/bedrock_probe_orders_screen.dart']!;
    expect(screen, contains('context.replace('));
    expect(screen, contains('onBack: () => context.go(Routes.home)'));
  });

  test('CRLF files stay CRLF', () {
    final plan = generateFeature(
      fakeProject(crlf: true),
      'bedrock_probe_notes',
      'bedrock_probe_note',
      templates: templates,
    );
    for (final content in plan.modified.values) {
      expect(content.replaceAll('\r\n', ''), isNot(contains('\n')));
    }
  });

  test('writing the plan then generating again is refused', () {
    final root = fakeProject();
    writePlan(
      root,
      generateFeature(
        root,
        'bedrock_probe_notes',
        'bedrock_probe_note',
        templates: templates,
      ),
    );
    expect(
      File(
        '${root.path}/lib/features/bedrock_probe_notes/domain/bedrock_probe_note.dart',
      ).existsSync(),
      isTrue,
    );
    expectRefusal(
      root,
      () => generateFeature(
        root,
        'bedrock_probe_notes',
        'bedrock_probe_note',
        templates: templates,
      ),
    );
  });

  test('an existing route constant is refused and nothing changes', () {
    final root = fakeProject();
    editFile(
      root,
      routesFile,
      (s) => s.replaceFirst(
        routeConstantsAnchor,
        "static const bedrockProbeNotes = '/x';\n  $routeConstantsAnchor",
      ),
    );
    expectRefusal(
      root,
      () => generateFeature(
        root,
        'bedrock_probe_notes',
        'bedrock_probe_note',
        templates: templates,
      ),
    );
  });

  test('an existing ARB key is refused and nothing changes', () {
    final root = fakeProject();
    editFile(
      root,
      'lib/l10n/app_ms.arb',
      (s) => s.replaceFirst('{', '{\n  "bedrockProbeNotesTitle": "x",'),
    );
    expectRefusal(
      root,
      () => generateFeature(
        root,
        'bedrock_probe_notes',
        'bedrock_probe_note',
        templates: templates,
      ),
    );
  });

  test('a missing anchor is refused and nothing changes', () {
    final root = fakeProject();
    editFile(root, routerFile, (s) => s.replaceFirst(routesAnchor, ''));
    expectRefusal(
      root,
      () => generateFeature(
        root,
        'bedrock_probe_notes',
        'bedrock_probe_note',
        templates: templates,
      ),
    );
  });

  test('a duplicated anchor is refused and nothing changes', () {
    final root = fakeProject();
    editFile(
      root,
      routesFile,
      (s) => s.replaceFirst(
        routeConstantsAnchor,
        '$routeConstantsAnchor\n  $routeConstantsAnchor',
      ),
    );
    expectRefusal(
      root,
      () => generateFeature(
        root,
        'bedrock_probe_notes',
        'bedrock_probe_note',
        templates: templates,
      ),
    );
  });

  test('invalid names are refused', () {
    final root = fakeProject();
    for (final (plural, singular) in [
      ('../escape', 'bedrock_probe_note'),
      ('switch', 'class'),
      ('bedrock_probe_notes', 'bedrock_probe_notes'),
    ]) {
      expect(
        () => generateFeature(root, plural, singular, templates: templates),
        throwsFormatException,
      );
    }
  });

  test('component writes the widget, a registered story and a test', () {
    final plan = generateComponent(
      fakeProject(),
      'bedrock_probe_pill',
      templates: templates,
    );
    expect(plan.created.keys, {
      'lib/shared/widgets/bedrock_probe_pill/bedrock_probe_pill.dart',
      'lib/catalog/stories/surfaces/bedrock_probe_pill_story.dart',
      'test/shared/widgets/bedrock_probe_pill_test.dart',
    });
    expect(
      plan.created['lib/shared/widgets/bedrock_probe_pill/bedrock_probe_pill.dart'],
      allOf(
        contains('class BedrockProbePill extends StatelessWidget'),
        contains('AppCard(child: child)'),
      ),
    );
    expect(
      plan.created['lib/catalog/stories/surfaces/bedrock_probe_pill_story.dart'],
      allOf(
        contains('final bedrockProbePillStory = WidgetStory('),
        contains('type: BedrockProbePill,'),
        contains('family: CatalogSection.surfaces,'),
        contains("'Default',"),
      ),
    );
    expect(
      plan.created['test/shared/widgets/bedrock_probe_pill_test.dart'],
      contains("import '../../support/pump_app.dart';"),
    );
    final registry = plan.modified[storyRegistryFile]!;
    expect(
      registry,
      contains(
        "import 'package:my_app/catalog/stories/surfaces/"
                " bedrock_probe_pill_story.dart';"
            .replaceAll('/ ', '/'),
      ),
    );
    expect(
      registry.indexOf('bedrockProbePillStory,'),
      lessThan(registry.indexOf(catalogStoriesAnchor)),
    );
    expect(plan.modified.keys, [storyRegistryFile]);
  });

  test('component --family puts the story in that family', () {
    final plan = generateComponent(
      fakeProject(),
      'bedrock_probe_pill',
      family: 'feedback',
      templates: templates,
    );
    expect(
      plan.created['lib/catalog/stories/feedback/bedrock_probe_pill_story.dart'],
      contains('family: CatalogSection.feedback,'),
    );
  });

  test('component refuses an unknown family', () {
    expect(
      () => generateComponent(
        fakeProject(),
        'bedrock_probe_pill',
        family: 'buttons',
        templates: templates,
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('actions, inputs, selection'),
        ),
      ),
    );
  });

  test('component without the anchor writes nothing', () {
    final root = fakeProject();
    editFile(
      root,
      storyRegistryFile,
      (s) => s.replaceAll(catalogStoriesAnchor, ''),
    );
    expectRefusal(
      root,
      () => generateComponent(root, 'bedrock_probe_pill', templates: templates),
    );
  });

  group('parseComponentArgs', () {
    test('name only defaults to surfaces', () {
      expect(parseComponentArgs(['status_pill']), (
        name: 'status_pill',
        family: 'surfaces',
      ));
    });
    test('--family', () {
      expect(parseComponentArgs(['status_pill', '--family', 'lists']), (
        name: 'status_pill',
        family: 'lists',
      ));
    });
    test('anything else is the usage', () {
      expect(
        () => parseComponentArgs(['status_pill', '--cached']),
        throwsFormatException,
      );
    });
  });

  test('--cached adds the cache and wires the database', () {
    final root = fakeProject();
    final version = currentSchemaVersion(
      File('${root.path}/$appDatabaseFile').readAsStringSync(),
      file: appDatabaseFile,
    );
    final plan = generateFeature(
      root,
      'bedrock_probe_orders',
      'bedrock_probe_order',
      templates: templates,
      mode: FeatureMode.cached,
    );
    const lib = 'lib/features/bedrock_probe_orders';
    expect(
      plan.created.keys,
      containsAll([
        '$lib/data/local/bedrock_probe_orders_tables.dart',
        '$lib/data/local/bedrock_probe_orders_dao.dart',
        '$lib/data/cached_bedrock_probe_orders_repository.dart',
        '$lib/data/sample_bedrock_probe_orders_repository.dart',
        'test/features/bedrock_probe_orders/bedrock_probe_orders_dao_test.dart',
        'test/features/bedrock_probe_orders/cached_bedrock_probe_orders_repository_test.dart',
      ]),
    );
    expect(
      plan.created['$lib/presentation/bedrock_probe_orders_screen.dart'],
      contains('AppSavedDataBanner('),
    );
    final all = plan.created.values.join('\n');
    expect(all, isNot(contains('{{')));

    final database = plan.modified[appDatabaseFile]!;
    expect(database, contains('int get schemaVersion => ${version + 1};'));
    for (final name in [
      'BedrockProbeOrderRecords,',
      'BedrockProbeOrderLists,',
      'BedrockProbeOrderListEntries,',
      'BedrockProbeOrdersDao,',
    ]) {
      expect(database, contains(name));
    }
    expect(
      database,
      contains(
        "import 'package:my_app/features/bedrock_probe_orders/data/local/bedrock_probe_orders_dao.dart';",
      ),
    );
    expect(plan.commands, databaseCommands);
    expect(plan.nextSteps, contains(contains('cache keeps working')));
    expect(
      database,
      contains('from${version}To${version + 1}: (m, schema) async {'),
    );
    expect(
      database.indexOf('schema.bedrockProbeOrderRecords'),
      lessThan(database.indexOf('schema.bedrockProbeOrderListEntries')),
    );
    expect(
      database.indexOf('schema.bedrockProbeOrderLists'),
      lessThan(database.indexOf('schema.bedrockProbeOrderListEntries')),
    );
  });

  test('--cached refuses a table class that already exists', () {
    final root = fakeProject();
    File('${root.path}/lib/x.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('class BedrockProbeOrderRecords {}');
    expectRefusal(
      root,
      () => generateFeature(
        root,
        'bedrock_probe_orders',
        'bedrock_probe_order',
        templates: templates,
        mode: FeatureMode.cached,
      ),
    );
  });

  test('--cached refuses a missing database anchor', () {
    final root = fakeProject();
    editFile(
      root,
      appDatabaseFile,
      (s) => s.replaceFirst(databaseTablesAnchor, ''),
    );
    expectRefusal(
      root,
      () => generateFeature(
        root,
        'bedrock_probe_orders',
        'bedrock_probe_order',
        templates: templates,
        mode: FeatureMode.cached,
      ),
    );
  });

  test('--local adds CRUD routes, 13 keys and drops the sample repository', () {
    final root = fakeProject();
    final plan = generateFeature(
      root,
      'bedrock_probe_notes',
      'bedrock_probe_note',
      templates: templates,
      mode: FeatureMode.local,
    );
    const lib = 'lib/features/bedrock_probe_notes';
    expect(
      plan.created.keys,
      isNot(contains('$lib/data/sample_bedrock_probe_notes_repository.dart')),
    );
    expect(
      plan.created.keys,
      containsAll([
        '$lib/data/local/bedrock_probe_notes_table.dart',
        '$lib/data/local/bedrock_probe_notes_dao.dart',
        '$lib/data/local_bedrock_probe_notes_repository.dart',
        '$lib/data/unavailable_bedrock_probe_notes_repository.dart',
        '$lib/presentation/bedrock_probe_note_form_screen.dart',
        'test/features/bedrock_probe_notes/fake_bedrock_probe_notes_repository.dart',
        'test/features/bedrock_probe_notes/bedrock_probe_note_form_screen_test.dart',
      ]),
    );
    expect(plan.created.values.join('\n'), isNot(contains('{{')));

    final routes = plan.modified[routesFile]!;
    expect(
      routes,
      contains(
        "static const bedrockProbeNoteNew = '/bedrock-probe-notes/new';",
      ),
    );
    expect(
      routes,
      contains(
        "static const bedrockProbeNoteEdit = '/bedrock-probe-notes/:id/edit';",
      ),
    );
    expect(
      routes,
      contains('static String bedrockProbeNoteEditPath(String id)'),
    );
    final router = plan.modified[routerFile]!;
    expect(
      router.indexOf('path: Routes.bedrockProbeNoteNew,'),
      lessThan(router.indexOf('path: Routes.bedrockProbeNoteEdit,')),
    );
    final policies = plan.modified[routePolicyFile]!;
    expect(policies, contains('RoutePolicy(Routes.bedrockProbeNoteNew),'));
    expect(policies, contains('RoutePolicy(Routes.bedrockProbeNoteEdit),'));

    final en =
        jsonDecode(
              plan.modified[arbs.firstWhere((a) => a.endsWith('_en.arb'))]!,
            )
            as Map<String, dynamic>;
    final keys = en.keys.where((k) => k.startsWith('bedrockProbeNotes'));
    expect(keys, hasLength(13));
    expect(
      en['bedrockProbeNotesDeleteConfirm'],
      'Delete this bedrock probe note? It is stored only on this device and '
      'cannot be recovered.',
    );
    expect(
      plan.modified[appDatabaseFile],
      contains('BedrockProbeNoteRecords,'),
    );
    expect(plan.commands, databaseCommands);
    expect(plan.nextSteps, contains(contains('ENABLE_DATABASE=true')));
  });

  group('database mode refusals', () {
    void expectRefusalWith(
      Directory root,
      FeatureMode mode,
      Matcher message,
    ) {
      final before = snapshot(root);
      expect(
        () => generateFeature(
          root,
          'bedrock_probe_orders',
          'bedrock_probe_order',
          templates: templates,
          mode: mode,
        ),
        throwsA(
          isA<GeneratorException>().having(
            (e) => e.message,
            'message',
            message,
          ),
        ),
      );
      expect(snapshot(root), before);
    }

    for (final mode in [FeatureMode.cached, FeatureMode.local]) {
      for (final name in [
        'BedrockProbeOrderRecords',
        'BedrockProbeOrderRecord',
        'BedrockProbeOrdersDao',
        'BedrockProbeOrder',
      ]) {
        test('--${mode.name} refuses an existing $name', () {
          final root = fakeProject();
          File('${root.path}/lib/app/clash.g.dart')
            ..createSync(recursive: true)
            ..writeAsStringSync('class $name {}');
          expectRefusalWith(root, mode, contains('class named $name'));
        });
      }

      test('--${mode.name} refuses a duplicated database anchor', () {
        final root = fakeProject();
        editFile(
          root,
          appDatabaseFile,
          (s) => s.replaceFirst(
            databaseDaosAnchor,
            '$databaseDaosAnchor\n    $databaseDaosAnchor',
          ),
        );
        expectRefusalWith(root, mode, contains('database-daos'));
      });
    }

    for (final args in [
      ['component', 'bedrock_probe_pill', '--cached'],
      ['component', 'bedrock_probe_pill', '--local'],
    ]) {
      test('${args.join(' ')} prints the usage and exits 64', () {
        final root = fakeProject();
        final before = snapshot(root);
        final result = Process.runSync(
          'dart',
          [File('tool/generate.dart').absolute.path, ...args],
          workingDirectory: root.path,
          runInShell: true,
        );
        expect(result.exitCode, 64);
        expect(result.stderr, contains('Usage: dart run tool/generate.dart'));
        expect(snapshot(root), before);
      });
    }
  });

  group('runDatabaseCommands', () {
    const commands = [
      ['a', 'one'],
      ['b', 'two'],
      ['c', 'three'],
    ];

    test('is true and silent about undo when every command succeeds', () async {
      final out = StringBuffer();
      final ok = await runDatabaseCommands(
        commands,
        run: (_, _) async => CommandOutcome.ok,
        out: out,
      );
      expect(ok, isTrue);
      expect(out.toString(), isNot(contains('git status')));
    });

    for (final outcome in [CommandOutcome.missing, CommandOutcome.failed]) {
      test('is false and stops when a command is ${outcome.name}', () async {
        final out = StringBuffer();
        final ran = <String>[];
        final ok = await runDatabaseCommands(
          commands,
          run: (exe, _) async {
            ran.add(exe);
            return exe == 'b' ? outcome : CommandOutcome.ok;
          },
          out: out,
        );
        expect(ok, isFalse);
        expect(ran, ['a', 'b']);
        final text = out.toString();
        expect(text, contains('Run these yourself, in order:'));
        expect(text, contains('  b two\n  c three'));
        expect(text, contains(databaseUndoNote));
        expect(text, contains('git status'));
        expect(text, contains('drift_schema_vN.json'));
        expect(text, contains('generated/schema_vN.dart'));
      });
    }

    test('no commands (plain feature, component) is true and silent', () async {
      final out = StringBuffer();
      expect(await runDatabaseCommands(const [], out: out), isTrue);
      expect(out.toString(), isEmpty);
    });
  });

  test('isCommandNotFound recognises POSIX and cmd.exe misses only', () {
    const cmdMessage =
        "'flutter' is not recognized as an internal or external command,\n"
        'operable program or batch file.';
    expect(isCommandNotFound(127, ''), isTrue);
    expect(isCommandNotFound(1, cmdMessage), isTrue);
    expect(isCommandNotFound(1, 'Some other failure'), isFalse);
    expect(isCommandNotFound(0, ''), isFalse);
  });
}
