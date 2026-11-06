import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/motion_example.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/pump_app.dart';

void main() {
  testWidgets('motion engine reaches target immediately under reduced motion', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Scaffold(body: MotionExample()),
      ),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('motion-sample'))).width,
      40,
    );
    await tester.tap(find.text('Animate'));
    await tester.pump();
    expect(
      tester.getSize(find.byKey(const ValueKey('motion-sample'))).width,
      160,
    );
    expect(tester.takeException(), isNull);
  });
}
