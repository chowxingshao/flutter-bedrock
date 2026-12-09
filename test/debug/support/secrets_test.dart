import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump_debug_panel.dart';
import 'secrets.dart';

const _token = 'access-SECRET-1234567890';

Matcher get _fails => throwsA(
  isA<TestFailure>().having(
    (e) => e.message,
    'message',
    contains('token fragment'),
  ),
);

void main() {
  testWidgets('fails when a Text shows the token', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDebugPanel(tester, const Text('prefix $_token'));
    expect(() => expectNoTokenText(tester, [_token]), _fails);
    handle.dispose();
  });

  testWidgets('fails when only semantics carry the token', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDebugPanel(
      tester,
      Semantics(label: _token, child: const SizedBox(width: 10, height: 10)),
    );
    expect(() => expectNoTokenText(tester, [_token]), _fails);
    handle.dispose();
  });

  testWidgets('fails when an input holds the token', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = TextEditingController(text: _token);
    addTearDown(controller.dispose);
    await pumpDebugPanel(tester, AppTextField(controller: controller));
    expect(() => expectNoTokenText(tester, [_token]), _fails);
    handle.dispose();
  });

  testWidgets('fails for a token in an offstage subtree', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDebugPanel(
      tester,
      const Offstage(child: Text(_token)),
    );
    expect(() => expectNoTokenText(tester, [_token]), _fails);
    handle.dispose();
  });

  testWidgets('passes with unrelated text', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDebugPanel(tester, const Text('nothing sensitive here'));
    expectNoTokenText(tester, [_token]);
    handle.dispose();
  });

  testWidgets('fails when nothing can be collected', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDebugPanel(tester, const SizedBox.shrink());
    expect(
      () => expectNoTokenText(tester, [_token]),
      throwsA(
        isA<TestFailure>().having(
          (e) => e.message,
          'message',
          contains('collected no text'),
        ),
      ),
    );
    handle.dispose();
  });
}
