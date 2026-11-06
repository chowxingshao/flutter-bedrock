import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../support/pump_app.dart';

void main() {
  testWidgets('retained screens do not collide during route hero transitions', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const IndexedStack(
        children: [
          AppScaffold(body: Text('First')),
          AppScaffold(body: Text('Second')),
        ],
      ),
    );
    unawaited(
      Navigator.of(tester.element(find.text('First'))).push<void>(
        MaterialPageRoute(builder: (_) => const Scaffold(body: Text('Next'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Next'), findsOneWidget);
  });
}
