import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generate.dart';
import '../../tool/generator/wiring.dart';

final templates = Directory('tool/templates');
const arbs = [
  'lib/l10n/app_en.arb',
  'lib/l10n/app_ms.arb',
  'lib/l10n/app_zh.arb',
];

/// A temp project with package `my_app` holding copies of the real files the
/// generator edits.
Directory fakeProject({bool crlf = false}) {
  final root = Directory.systemTemp.createTempSync('bedrock-generate-test-');
  addTearDown(() => root.deleteSync(recursive: true));
  File('${root.path}/pubspec.yaml').writeAsStringSync('name: my_app\n');
  for (final path in [routesFile, routerFile, ...arbs]) {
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
  test('feature renders every template with the package and no placeholders', () {
    final plan = generateFeature(
      fakeProject(),
      'purchase_orders',
      'purchase_order',
      templates: templates,
    );
    expect(plan.created.keys.toSet(), {
      'lib/features/purchase_orders/domain/purchase_order.dart',
      'lib/features/purchase_orders/domain/purchase_orders_repository.dart',
      'lib/features/purchase_orders/data/sample_purchase_orders_repository.dart',
      'lib/features/purchase_orders/presentation/purchase_orders_controller.dart',
      'lib/features/purchase_orders/presentation/purchase_orders_screen.dart',
      'test/features/purchase_orders/purchase_orders_repository_test.dart',
      'test/features/purchase_orders/purchase_orders_screen_test.dart',
    });
    final all = plan.created.values.join('\n');
    expect(all, isNot(contains('{{')));
    expect(all, contains('package:my_app/'));
    expect(all, isNot(contains('package:flutter_bedrock')));
    expect(RegExp(r'(?<!App)ListTile\(').hasMatch(all), isFalse);
  });

  test('feature wires route constants, GoRoute, import and ARB keys', () {
    final plan = generateFeature(
      fakeProject(),
      'purchase_orders',
      'purchase_order',
      templates: templates,
    );
    final routes = plan.modified[routesFile]!;
    expect(
      routes,
      contains("static const purchaseOrders = '/purchase-orders';"),
    );
    expect(
      routes,
      contains("static const purchaseOrdersName = 'purchase-orders';"),
    );
    expect(
      routes.indexOf('purchaseOrdersName'),
      lessThan(routes.indexOf(routeConstantsAnchor)),
    );

    final router = plan.modified[routerFile]!;
    expect(router, contains('path: Routes.purchaseOrders,'));
    expect(
      router,
      contains('builder: (_, _) => const PurchaseOrdersScreen(),'),
    );
    expect(
      router,
      contains(
        "import 'package:my_app/features/purchase_orders/presentation/purchase_orders_screen.dart';",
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
      expect(decoded['purchaseOrdersTitle'], 'Purchase orders');
      expect(decoded['purchaseOrdersEmpty'], 'No purchase orders yet');
      keySets.add(decoded.keys.where((key) => !key.startsWith('@')).toSet());
    }
    expect(keySets[1], keySets[0]);
    expect(keySets[2], keySets[0]);
    expect(plan.nextSteps.first, contains('app_ms.arb'));
    expect(
      plan.nextSteps,
      contains(contains('context.pushNamed(Routes.purchaseOrdersName)')),
    );
  });

  test('CRLF files stay CRLF', () {
    final plan = generateFeature(
      fakeProject(crlf: true),
      'notes',
      'note',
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
      generateFeature(root, 'notes', 'note', templates: templates),
    );
    expect(
      File('${root.path}/lib/features/notes/domain/note.dart').existsSync(),
      isTrue,
    );
    expectRefusal(
      root,
      () => generateFeature(root, 'notes', 'note', templates: templates),
    );
  });

  test('an existing route constant is refused and nothing changes', () {
    final root = fakeProject();
    editFile(
      root,
      routesFile,
      (s) => s.replaceFirst(
        routeConstantsAnchor,
        "static const notes = '/x';\n  $routeConstantsAnchor",
      ),
    );
    expectRefusal(
      root,
      () => generateFeature(root, 'notes', 'note', templates: templates),
    );
  });

  test('an existing ARB key is refused and nothing changes', () {
    final root = fakeProject();
    editFile(
      root,
      'lib/l10n/app_ms.arb',
      (s) => s.replaceFirst('{', '{\n  "notesTitle": "x",'),
    );
    expectRefusal(
      root,
      () => generateFeature(root, 'notes', 'note', templates: templates),
    );
  });

  test('a missing anchor is refused and nothing changes', () {
    final root = fakeProject();
    editFile(root, routerFile, (s) => s.replaceFirst(routesAnchor, ''));
    expectRefusal(
      root,
      () => generateFeature(root, 'notes', 'note', templates: templates),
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
      () => generateFeature(root, 'notes', 'note', templates: templates),
    );
  });

  test('invalid names are refused', () {
    final root = fakeProject();
    for (final (plural, singular) in [
      ('../escape', 'note'),
      ('switch', 'class'),
      ('notes', 'notes'),
    ]) {
      expect(
        () => generateFeature(root, plural, singular, templates: templates),
        throwsFormatException,
      );
    }
  });

  test('component wraps AppCard and edits nothing', () {
    final plan = generateComponent(
      fakeProject(),
      'status_pill',
      templates: templates,
    );
    expect(plan.modified, isEmpty);
    expect(
      plan.created['lib/shared/widgets/status_pill/status_pill.dart'],
      allOf(
        contains('class StatusPill extends StatelessWidget'),
        contains('AppCard(child: child)'),
        contains(
          "import 'package:my_app/shared/widgets/app_card/app_card.dart';",
        ),
      ),
    );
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
