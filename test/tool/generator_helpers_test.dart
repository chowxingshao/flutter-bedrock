import 'dart:io';

import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/generator/imports.dart';
import '../../tool/generator/names.dart';
import '../../tool/generator/plan.dart';
import '../../tool/generator/templates.dart';

Directory tempDir() {
  final dir = Directory.systemTemp.createTempSync('bedrock-helpers-');
  addTearDown(() => dir.deleteSync(recursive: true));
  return dir;
}

void main() {
  group('names', () {
    test('derives every feature placeholder from snake_case names', () {
      expect(
        featurePlaceholders(
          package: 'my_app',
          plural: 'purchase_orders',
          singular: 'purchase_order',
        ),
        {
          'package': 'my_app',
          'plural': 'purchase_orders',
          'singular': 'purchase_order',
          'Plural': 'PurchaseOrders',
          'Singular': 'PurchaseOrder',
          'pluralCamel': 'purchaseOrders',
          'pluralKebab': 'purchase-orders',
          'pluralWords': 'purchase orders',
          'singularWords': 'purchase order',
          'singularCamel': 'purchaseOrder',
          'singularKebab': 'purchase-order',
          'pluralSentence': 'Purchase orders',
        },
      );
    });

    test('derives component placeholders', () {
      expect(componentPlaceholders(package: 'my_app', name: 'status_pill'), {
        'package': 'my_app',
        'name': 'status_pill',
        'Name': 'StatusPill',
        'nameCamel': 'statusPill',
        'family': 'surfaces',
      });
    });

    test('rejects unusable names', () {
      for (final bad in ['../escape', 'Notes', 'switch', 'with space', '']) {
        expect(
          () =>
              featurePlaceholders(package: 'a', plural: bad, singular: 'note'),
          throwsFormatException,
          reason: bad,
        );
      }
      expect(
        () => featurePlaceholders(
          package: 'a',
          plural: 'notes',
          singular: 'notes',
        ),
        throwsFormatException,
      );
    });

    test(
      'refuses names whose class clashes with Flutter or template types',
      () {
        for (final pair in [
          ['notifications', 'notification', 'Notification'],
          ['pages', 'page', 'Page'],
          ['results', 'result', 'Result'],
        ]) {
          expect(
            () => featurePlaceholders(
              package: 'a',
              plural: pair[0],
              singular: pair[1],
            ),
            throwsA(
              isA<FormatException>().having(
                (e) => e.message,
                'message',
                allOf(contains(pair[2]), contains('prefixed')),
              ),
            ),
            reason: pair[1],
          );
        }
        expect(
          () => componentPlaceholders(package: 'a', name: 'card'),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              allOf(contains('Card'), contains('prefixed')),
            ),
          ),
        );
        for (final pair in [
          ['categories', 'category'],
          ['purchase_orders', 'purchase_order'],
        ]) {
          expect(
            featurePlaceholders(
              package: 'a',
              plural: pair[0],
              singular: pair[1],
            ),
            isNotEmpty,
          );
        }
      },
    );

    test('sentence case capitalises only the first letter', () {
      expect(sentenceCase('purchase orders'), 'Purchase orders');
    });

    test('reads the package name from pubspec.yaml', () {
      final root = tempDir();
      File('${root.path}/pubspec.yaml').writeAsStringSync('name: my_app\n');
      expect(packageName(root), 'my_app');
    });
  });

  group('imports', () {
    test('sorts dart, package, then relative imports and keeps the rest', () {
      const source =
          '// header\n'
          "import 'package:b/b.dart';\n"
          "import '../x.dart';\n"
          "import 'dart:io';\n"
          "import 'package:a/a.dart';\n"
          '\n'
          'void main() {}\n';
      expect(
        sortImportBlock(source),
        '// header\n'
        "import 'dart:io';\n"
        '\n'
        "import 'package:a/a.dart';\n"
        "import 'package:b/b.dart';\n"
        '\n'
        "import '../x.dart';\n"
        '\n'
        'void main() {}\n',
      );
    });

    test('keeps CRLF line endings', () {
      const source = "import 'package:b/b.dart';\r\nimport 'dart:io';\r\n";
      expect(
        sortImportBlock(source),
        "import 'dart:io';\r\n\r\nimport 'package:b/b.dart';\r\n",
      );
      expect(newlineOf(source), '\r\n');
    });
  });

  group('templates', () {
    test('fills path and content placeholders and sorts imports', () {
      final dir = tempDir();
      File('${dir.path}/lib/__plural__/__singular__.dart.tmpl')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          "import 'package:{{package}}/b.dart';\n"
          "import 'dart:io';\n"
          'class {{Singular}} {}\n',
        );
      final rendered = renderTemplates(dir, {
        'package': 'app',
        'plural': 'notes',
        'singular': 'note',
        'Singular': 'Note',
      });
      expect(rendered, {
        'lib/notes/note.dart':
            "import 'dart:io';\n\nimport 'package:app/b.dart';\nclass Note {}\n",
      });
    });

    test('refuses leftover placeholders', () {
      final dir = tempDir();
      File('${dir.path}/a.dart.tmpl').writeAsStringSync('{{missing}}');
      expect(
        () => renderTemplates(dir, {'package': 'app'}),
        throwsA(isA<GeneratorException>()),
      );
    });

    test('refuses a missing template directory', () {
      expect(
        () => renderTemplates(Directory('does/not/exist'), {}),
        throwsA(isA<GeneratorException>()),
      );
    });
  });

  group('plan', () {
    test('refuses to overwrite an existing file', () {
      final root = tempDir();
      File('${root.path}/lib/a.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('x');
      expect(
        () => checkCreateTargets(root, ['lib/a.dart']),
        throwsA(isA<GeneratorException>()),
      );
      expect(() => checkCreateTargets(root, ['lib/b.dart']), returnsNormally);
    });

    test('writes created and modified files', () {
      final root = tempDir();
      writePlan(
        root,
        const GenerationPlan(
          created: {'lib/new/a.dart': 'a'},
          modified: {'lib/b.arb': 'b'},
          nextSteps: [],
        ),
      );
      expect(File('${root.path}/lib/new/a.dart').readAsStringSync(), 'a');
      expect(File('${root.path}/lib/b.arb').readAsStringSync(), 'b');
    });

    test('lists only Dart files for formatting', () {
      const plan = GenerationPlan(
        created: {'lib/b.dart': '', 'lib/x.arb': ''},
        modified: {'lib/a.dart': ''},
        nextSteps: [],
      );
      expect(plan.dartFiles, ['lib/a.dart', 'lib/b.dart']);
    });
  });

  test('catalogFamilies matches CatalogSection', () {
    expect(catalogFamilies, [for (final s in CatalogSection.values) s.name]);
  });
}
