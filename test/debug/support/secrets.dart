import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fails when any 8-character fragment of [tokens] appears in:
/// - the data (or span text) of every `Text` in the widget tree, including
///   offstage, inactive-route and kept-alive subtrees;
/// - the text of every `EditableText` controller, likewise;
/// - the label, value and hint of every semantics node, starting at the
///   semantics root (so dialogs, overlays and other Scaffolds are covered),
///   or at [root] when given to narrow the check to one subtree.
///
/// Semantics must be enabled first: `final handle = tester.ensureSemantics();`
/// and call `handle.dispose()` at the end of the test body (a tear-down runs
/// too late for the framework's leak check).
///
/// Also fails when nothing at all was collected, so a broken collection can
/// never pass as "no token found".
void expectNoTokenText(
  WidgetTester tester,
  List<String> tokens, {
  Finder? root,
}) {
  final texts = <String>[
    for (final w in tester.widgetList<Text>(
      find.byType(Text, skipOffstage: false),
    ))
      w.data ?? w.textSpan?.toPlainText() ?? '',
    for (final w in tester.widgetList<EditableText>(
      find.byType(EditableText, skipOffstage: false),
    ))
      w.controller.text,
  ];
  final SemanticsNode semantics;
  if (root != null) {
    semantics = tester.getSemantics(root);
  } else {
    final rootNode = tester
        .binding
        .renderViews
        .first
        .owner
        ?.semanticsOwner
        ?.rootSemanticsNode;
    if (rootNode == null) {
      fail('Semantics are not enabled: call tester.ensureSemantics() first.');
    }
    semantics = rootNode;
  }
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
  if (texts.every((text) => text.isEmpty)) {
    fail('expectNoTokenText collected no text at all: the check is vacuous.');
  }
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
