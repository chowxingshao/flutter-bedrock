import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_bottom_navigation_bar/app_bottom_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host({
    required int currentIndex,
    required ValueChanged<int> onSelect,
  }) {
    return MaterialApp(
      theme: AppTheme.of(),
      home: Scaffold(
        bottomNavigationBar: AppBottomNavigationBar(
          currentIndex: currentIndex,
          onSelect: onSelect,
          items: const [
            AppBottomNavItem(icon: AppIcons.home, label: 'Home'),
            AppBottomNavItem(icon: AppIcons.settings, label: 'Settings'),
          ],
        ),
      ),
    );
  }

  testWidgets(
    'renders one destination per item and highlights the current one',
    (
      tester,
    ) async {
      await tester.pumpWidget(host(currentIndex: 0, onSelect: (_) {}));

      expect(find.byType(NavigationDestination), findsNWidgets(2));
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);

      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.selectedIndex, 0);
    },
  );

  testWidgets('tapping a destination invokes onSelect with its index', (
    tester,
  ) async {
    int? selected;
    await tester.pumpWidget(
      host(currentIndex: 0, onSelect: (i) => selected = i),
    );

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(selected, 1);
  });
}
