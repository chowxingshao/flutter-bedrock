import 'package:flutter_bedrock/shared/widgets/motion/app_text_hero.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

void main() {
  testWidgets('the item name flies from the list to the detail heading', (
    tester,
  ) async {
    await pumpRouter(tester, null);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desk lamp'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(appTextHeroShuttleKey), findsOneWidget);
    await tester.pumpAndSettle();
    // The detail heading is an AppTextHero with the item's name.
    expect(
      find.widgetWithText(AppTextHero, 'Desk lamp'),
      findsOneWidget,
    );
  });
}
