import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_text_hero.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app({bool disableAnimations = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(
                  body: AppTextHero(
                    tag: 't',
                    text: 'Lamp',
                    style: TextStyle(fontSize: 32),
                  ),
                ),
              ),
            ),
            child: const AppTextHero(tag: 't', text: 'Lamp'),
          ),
        ),
      ),
    ),
  );

  testWidgets('flies with a text shuttle between routes', (tester) async {
    await tester.pumpWidget(app());
    await tester.tap(find.text('Lamp'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(appTextHeroShuttleKey), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(appTextHeroShuttleKey), findsNothing);
  });

  testWidgets('on pop the shuttle starts at the detail style', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.tap(find.text('Lamp'));
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    final style = tester
        .widget<DefaultTextStyle>(
          find
              .ancestor(
                of: find.byKey(appTextHeroShuttleKey),
                matching: find.byType(DefaultTextStyle),
              )
              .first,
        )
        .style;
    // The pushed route's hero is 32; the list side is the default 14.
    expect(style.fontSize, greaterThan(30));
    await tester.pumpAndSettle();
    expect(find.byKey(appTextHeroShuttleKey), findsNothing);
  });

  testWidgets('reduced motion: no flight', (tester) async {
    await tester.pumpWidget(app(disableAnimations: true));
    await tester.tap(find.text('Lamp'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(appTextHeroShuttleKey), findsNothing);
    await tester.pumpAndSettle();
  });
}
