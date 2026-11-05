import 'package:flutter_bedrock/shared/widgets/feedback/app_content_transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(
    Widget child, {
    bool disableAnimations = false,
  }) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(home: Scaffold(body: child)),
  );

  testWidgets('renders the child', (tester) async {
    await tester.pumpWidget(
      host(const AppContentTransition(child: Text('hello'))),
    );
    expect(find.text('hello'), findsOneWidget);
  });

  testWidgets('fades through when the child changes, settling on the new one', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const AppContentTransition(child: Text('one', key: ValueKey('one'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('one'), findsOneWidget);

    await tester.pumpWidget(
      host(
        const AppContentTransition(child: Text('two', key: ValueKey('two'))),
      ),
    );
    // Mid-transition, the outgoing child may still be present.
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('two'), findsOneWidget);
    expect(find.text('one'), findsNothing);
  });

  testWidgets('reduced motion still swaps to the new child', (tester) async {
    await tester.pumpWidget(
      host(
        const AppContentTransition(child: Text('one', key: ValueKey('one'))),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      host(
        const AppContentTransition(child: Text('two', key: ValueKey('two'))),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('two'), findsOneWidget);
    expect(find.text('one'), findsNothing);
  });
}
