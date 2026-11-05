import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/app/shell/shell_branch_container.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> platformCalls;

  setUp(() {
    platformCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          platformCalls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Widget host(
    int currentIndex,
    List<Widget> children, {
    bool disableAnimations = false,
  }) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: ShellBranchContainer(
        currentIndex: currentIndex,
        children: children,
      ),
    ),
  );

  // skipOffstage: false — the default Finder excludes an Offstage widget
  // *itself* once its own `offstage` field is true, which would hide every
  // non-painted branch from these lookups. `.where` drops the Navigator's
  // own unrelated Offstage(child: PageStorage) wrapper around the route.
  List<Offstage> branchOffstages(WidgetTester tester) => tester
      .widgetList<Offstage>(find.byType(Offstage, skipOffstage: false))
      .where((o) => o.child is TickerMode)
      .toList();

  bool offstageAt(WidgetTester tester, int index) =>
      branchOffstages(tester)[index].offstage;

  // Read off each branch's own TickerMode (its Offstage's direct child)
  // rather than a top-level `find.byType(TickerMode)` — the Overlay/Navigator
  // machinery hosting this widget in tests has its own unrelated TickerModes
  // ahead of these in tree order.
  bool tickerEnabledAt(WidgetTester tester, int index) =>
      (branchOffstages(tester)[index].child! as TickerMode).enabled;

  // Scoped to descendants of ShellBranchContainer — MaterialApp's own
  // initial-route page transition also builds a FadeTransition, which an
  // unscoped `find.byType` would pick up ahead of the one under test.
  double opacityOf(WidgetTester tester) => tester
      .widget<FadeTransition>(
        find.descendant(
          of: find.byType(ShellBranchContainer),
          matching: find.byType(FadeTransition),
        ),
      )
      .opacity
      .value;

  int selectionHapticCount(List<MethodCall> calls) => calls
      .where((c) => c.arguments == 'HapticFeedbackType.selectionClick')
      .length;

  const branches = [Text('A'), Text('B'), Text('C')];

  testWidgets('only the current branch is onstage and ticking', (
    tester,
  ) async {
    await tester.pumpWidget(host(0, branches));
    expect(offstageAt(tester, 0), isFalse);
    expect(offstageAt(tester, 1), isTrue);
    expect(offstageAt(tester, 2), isTrue);
    expect(tickerEnabledAt(tester, 0), isTrue);
    expect(tickerEnabledAt(tester, 1), isFalse);
    expect(tickerEnabledAt(tester, 2), isFalse);
    expect(opacityOf(tester), 1.0);
  });

  testWidgets('switching branches fades the old one out, then the new one in', (
    tester,
  ) async {
    await tester.pumpWidget(host(0, branches));
    await tester.pumpWidget(host(1, branches));

    // Mid fade-out: still painting the OLD branch, opacity dropping.
    await tester.pump(const Duration(milliseconds: 16));
    expect(offstageAt(tester, 0), isFalse);
    expect(offstageAt(tester, 1), isTrue);
    expect(opacityOf(tester), lessThan(1.0));

    await tester.pumpAndSettle();
    // Settled: painted branch has swapped and faded fully back in.
    expect(offstageAt(tester, 0), isTrue);
    expect(offstageAt(tester, 1), isFalse);
    expect(opacityOf(tester), 1.0);
  });

  testWidgets(
    'rapid switching settles on the final index, not every intermediate one',
    (tester) async {
      await tester.pumpWidget(host(0, branches));
      await tester.pumpWidget(host(1, branches));
      await tester.pump(const Duration(milliseconds: 16));
      // Retarget mid-fade, before the 0->1 transition even settles.
      await tester.pumpWidget(host(2, branches));

      await tester.pumpAndSettle();
      expect(offstageAt(tester, 0), isTrue);
      expect(offstageAt(tester, 1), isTrue);
      expect(offstageAt(tester, 2), isFalse);
      expect(opacityOf(tester), 1.0);
    },
  );

  testWidgets('fires exactly one selection haptic per branch change', (
    tester,
  ) async {
    await tester.pumpWidget(host(0, branches));
    expect(selectionHapticCount(platformCalls), 0);

    await tester.pumpWidget(host(1, branches));
    await tester.pumpAndSettle();
    expect(selectionHapticCount(platformCalls), 1);

    // Rebuilding with the same index fires no additional haptic.
    await tester.pumpWidget(host(1, branches));
    await tester.pumpAndSettle();
    expect(selectionHapticCount(platformCalls), 1);
  });

  testWidgets('reduced motion snaps to the new branch on the next pump', (
    tester,
  ) async {
    await tester.pumpWidget(host(0, branches, disableAnimations: true));
    await tester.pumpWidget(host(1, branches, disableAnimations: true));
    await tester.pump();

    expect(offstageAt(tester, 0), isTrue);
    expect(offstageAt(tester, 1), isFalse);
    expect(opacityOf(tester), 1.0);
  });
}
