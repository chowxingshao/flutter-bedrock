import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/pump_app.dart';

void main() {
  testWidgets('scrolls instead of overflowing a short slot at 2x text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      Scaffold(
        body: SizedBox(
          height: 200,
          child: AppErrorView(
            exception: const NetworkException('No connection'),
            onRetry: () {},
          ),
        ),
      ),
      surfaceSize: const Size(640, 360),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  testWidgets('still shrink-wraps in an unbounded slot', (tester) async {
    await pumpApp(
      tester,
      Scaffold(
        body: ListView(children: const [AppEmptyState(title: 'Nothing')]),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      find.descendant(
        of: find.byType(AppEmptyState),
        matching: find.byType(SingleChildScrollView),
      ),
      findsNothing,
    );
  });
}
