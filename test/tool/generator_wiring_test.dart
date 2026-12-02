import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generator/plan.dart';
import '../../tool/generator/wiring.dart';

void main() {
  group('insertAtAnchor', () {
    const source =
        'class R {\n'
        '  static const a = 1;\n'
        '  // bedrock:anchor x\n'
        '}\n';

    test('inserts above the marker with its indentation', () {
      expect(
        insertAtAnchor(
          source,
          anchor: '// bedrock:anchor x',
          snippet: 'static const b = 2;\nstatic const c = 3;',
          file: 'r.dart',
        ),
        'class R {\n'
        '  static const a = 1;\n'
        '  static const b = 2;\n'
        '  static const c = 3;\n'
        '  // bedrock:anchor x\n'
        '}\n',
      );
    });

    test('keeps CRLF', () {
      final crlf = source.replaceAll('\n', '\r\n');
      final result = insertAtAnchor(
        crlf,
        anchor: '// bedrock:anchor x',
        snippet: 'static const b = 2;',
        file: 'r.dart',
      );
      expect(result.replaceAll('\r\n', ''), isNot(contains('\n')));
    });

    test('names the missing marker', () {
      expect(
        () => insertAtAnchor(
          'class R {}\n',
          anchor: '// bedrock:anchor x',
          snippet: 'x',
          file: 'r.dart',
        ),
        throwsA(
          isA<GeneratorException>().having(
            (e) => e.message,
            'message',
            allOf(contains('r.dart'), contains('// bedrock:anchor x')),
          ),
        ),
      );
    });

    test('refuses a duplicated marker', () {
      expect(
        () => insertAtAnchor(
          '// bedrock:anchor x\n// bedrock:anchor x\n',
          anchor: '// bedrock:anchor x',
          snippet: 'x',
          file: 'r.dart',
        ),
        throwsA(isA<GeneratorException>()),
      );
    });
  });

  group('addImport', () {
    const source =
        "import 'package:z/z.dart';\nimport 'package:a/a.dart';\n\nvoid f() {}\n";

    test('adds the import in sorted position', () {
      expect(
        addImport(source, "import 'package:m/m.dart';"),
        "import 'package:a/a.dart';\n"
        "import 'package:m/m.dart';\n"
        "import 'package:z/z.dart';\n"
        '\n'
        'void f() {}\n',
      );
    });

    test('is a no-op when the import exists', () {
      final once = addImport(source, "import 'package:m/m.dart';");
      expect(addImport(once, "import 'package:m/m.dart';"), once);
    });
  });

  group('insertArbEntries', () {
    const arb = '{\n  "@@locale": "en",\n  "a": "A"\n}\n';

    test('appends escaped entries and stays valid JSON', () {
      final result = insertArbEntries(arb, {'b': 'B "q"'}, file: 'app_en.arb');
      expect(
        result,
        '{\n  "@@locale": "en",\n  "a": "A",\n  "b": "B \\"q\\""\n}\n',
      );
      expect((jsonDecode(result) as Map<String, dynamic>)['b'], 'B "q"');
    });

    test('handles an empty object', () {
      expect(
        insertArbEntries('{\n}\n', {'b': 'B'}, file: 'x.arb'),
        '{\n  "b": "B"\n}\n',
      );
    });

    test('keeps CRLF', () {
      final result = insertArbEntries(
        arb.replaceAll('\n', '\r\n'),
        {'b': 'B'},
        file: 'x.arb',
      );
      expect(result.replaceAll('\r\n', ''), isNot(contains('\n')));
    });

    test('refuses an existing key', () {
      expect(
        () => insertArbEntries(arb, {'a': 'again'}, file: 'app_en.arb'),
        throwsA(isA<GeneratorException>()),
      );
    });
  });
}
