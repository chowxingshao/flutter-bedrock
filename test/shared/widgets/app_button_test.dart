import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('renders its label and fires onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(AppButton(label: 'Save', onPressed: () => taps++)),
    );

    expect(find.text('Save'), findsOneWidget);
    await tester.tap(find.byType(AppButton));
    // The release spring is still ticking at teardown otherwise — it
    // settles, so this terminates.
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('shows a spinner and ignores taps while loading', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(AppButton(label: 'Save', isLoading: true, onPressed: () => taps++)),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Save'), findsNothing);

    await tester.tap(find.byType(AppButton));
    // No pumpAndSettle here: the loading spinner animates forever, so a
    // bounded pump (tester.tap's own) is enough — the button is disabled
    // while loading, so no press spring ever starts to settle.
    await tester.pump();
    expect(taps, 0);
  });

  testWidgets('is disabled when onPressed is null', (tester) async {
    await tester.pumpWidget(host(const AppButton(label: 'Disabled')));

    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });
}
