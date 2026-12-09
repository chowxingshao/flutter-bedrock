import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fails when any 8-character fragment of [tokens] appears in a rendered
/// `Text`, an `EditableText`, or the semantics tree under [root] (the whole
/// app when null). Enable semantics first:
/// `final handle = tester.ensureSemantics(); dispose it at the end of the test (a tear-down runs too late)..
void expectNoTokenText(
  WidgetTester tester,
  List<String> tokens, {
  Finder? root,
}) {
  final texts = <String>[
    for (final w in tester.widgetList<Text>(find.byType(Text)))
      w.data ?? w.textSpan?.toPlainText() ?? '',
    for (final w in tester.widgetList<EditableText>(find.byType(EditableText)))
      w.controller.text,
  ];
  final semantics = tester.getSemantics(root ?? find.byType(Scaffold).first);
  void collect(SemanticsNode node) {
    texts
      ..add(node.label)
      ..add(node.value)
      ..add(node.hint);
    node.visitChildren((child) {
      collect(child);
      return true;
    });
  }

  collect(semantics);
  for (final token in tokens) {
    for (var i = 0; i + 8 <= token.length; i++) {
      final piece = token.substring(i, i + 8);
      for (final text in texts) {
        expect(
          text.contains(piece),
          isFalse,
          reason: 'token fragment "$piece" in "$text"',
        );
      }
    }
  }
}
