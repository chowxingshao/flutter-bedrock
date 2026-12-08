import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_overlay.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';
import 'package:flutter_test/flutter_test.dart';

class _Counter extends StatefulWidget {
  const _Counter();
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => count++),
    child: Text('count $count'),
  );
}

Future<void> _pump(
  WidgetTester tester,
  PrivacyScreenMode mode, {
  ThemeMode theme = ThemeMode.light,
}) => tester.pumpWidget(
  MaterialApp(
    theme: ThemeData(brightness: Brightness.light),
    darkTheme: ThemeData(brightness: Brightness.dark),
    themeMode: theme,
    builder: (context, child) => PrivacyOverlay(mode: mode, child: child!),
    home: const Scaffold(body: Center(child: _Counter())),
  ),
);

Future<void> _lifecycle(WidgetTester tester, AppLifecycleState state) async {
  tester.binding.handleAppLifecycleStateChanged(state);
  await tester.pump();
}

void main() {
  final cover = find.byKey(PrivacyOverlay.coverKey);

  testWidgets('overlay mode covers while not resumed and keeps state', (
    tester,
  ) async {
    await _pump(tester, PrivacyScreenMode.overlay);
    await _lifecycle(tester, AppLifecycleState.resumed);
    await tester.tap(find.text('count 0'));
    await tester.pump();
    expect(cover, findsNothing);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      await _lifecycle(tester, state);
      expect(cover, findsOneWidget, reason: '$state');
    }
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
    ]) {
      await _lifecycle(tester, state);
      expect(cover, findsOneWidget, reason: '$state');
    }
    await _lifecycle(tester, AppLifecycleState.resumed);
    expect(cover, findsNothing);
    expect(find.text('count 1'), findsOneWidget);
  });

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('the cover is the full-screen surface colour ($theme)', (
      tester,
    ) async {
      await _pump(tester, PrivacyScreenMode.overlay, theme: theme);
      await _lifecycle(tester, AppLifecycleState.resumed);
      await _lifecycle(tester, AppLifecycleState.inactive);
      final box = tester.widget<ColoredBox>(
        find.descendant(of: cover, matching: find.byType(ColoredBox)),
      );
      final context = tester.element(find.byType(_Counter));
      expect(box.color, Theme.of(context).colorScheme.surface);
      expect(
        tester.getSize(cover),
        tester.view.physicalSize / tester.view.devicePixelRatio,
      );
      await _lifecycle(tester, AppLifecycleState.resumed);
    });
  }

  for (final mode in [PrivacyScreenMode.off, PrivacyScreenMode.native]) {
    testWidgets('$mode: lifecycle changes never add a cover', (tester) async {
      await _pump(tester, mode);
      await _lifecycle(tester, AppLifecycleState.resumed);
      await _lifecycle(tester, AppLifecycleState.inactive);
      expect(cover, findsNothing);
      await _lifecycle(tester, AppLifecycleState.resumed);
    });
  }
}
