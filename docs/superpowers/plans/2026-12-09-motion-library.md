# Common Motion Library Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Six shared motion widgets (`AppShake`, `AppPop`, `AppPulse`, `AppCountUp`, `AppSwap`, `AppExpand`), three motion recipes, one consistent reduced-motion rule across the app's motion, and two new token-guard rules.

**Architecture:** Widgets live in `lib/shared/widgets/motion/`. Timed on-demand effects use a native `AnimationController` (shake and pop share a `TriggeredMotion` mixin); count-up uses Motor; swap uses `AnimatedSwitcher`; expand uses a `ClipRect` + `Align(heightFactor)` like `ExpansionTile`. Each widget reads `context.reduceMotion` and degrades to its rest or end state. The Items list → detail `Hero` uses a small shared `AppTextHero` (text-style-blending shuttle) and a new `AppListTile.titleHeroTag`.

**Tech Stack:** Flutter (Android/iOS), Riverpod 3, go_router, Motor 1.1.0, flutter_animate 4.5 (unchanged use), flutter_test.

**Spec:** `docs/superpowers/specs/2026-12-09-motion-library-design.md`

## Global Constraints

- No new or upgraded dependencies; no native changes.
- Every timing comes from `AppDuration`, every curve from `AppCurve`, every scale from `AppScale`, the shake distance from `AppMotion.shakeDistance`. No `Curves.*` outside `lib/shared/theme/`. No `package:flutter_animate` import outside `lib/shared/` and `lib/bootstrap.dart`.
- Every public widget in `lib/shared/widgets` has a catalog story registered in `lib/catalog/stories/story_registry.dart` (above `// bedrock:anchor catalog-stories`; never delete or rename the anchor). Story labels are English literals; sample content reuses existing ARB keys (`catalogSample`, `catalogAnimate`, ...) through `AppLocalizations.of(context)`. Do not add ARB keys for stories or showcases.
- Under reduced motion (`context.reduceMotion`): shake, pop and pulse do not move; count-up and expand jump to the end; swap cross-fades at `AppMotion.fade` (micro) with no scale; heroes are off.
- `import` hygiene: the analyzer runs with `--fatal-infos`. If a file already imports `shared/theme/resources/app_dimens.dart` (a barrel that re-exports `app_scale.dart`, `app_duration.dart`, `app_curve.dart`), do not also import those files directly (`unnecessary_import`).
- Stage files explicitly (`git add <paths>`), never `git add -A` / `git add .`: other implementers may be working in the same checkout, and `.env.dev` holds the owner's uncommitted edit that must never be committed. If `git commit` hits `index.lock`, wait a few seconds and retry.
- Commit messages: Conventional Commits, ending with the line `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` after a blank line.
- Commands run from the repo root `C:\Users\user\Desktop\JackyProject\Flutter Template\flutter-bedrock`. Use `flutter test --no-pub <path>` for focused runs.

---

### Task 1: Motion tokens

**Files:**
- Modify: `lib/shared/theme/resources/app_scale.dart`
- Modify: `lib/shared/theme/resources/app_duration.dart`
- Modify: `lib/shared/theme/resources/app_curve.dart` (doc of `overshoot` only)
- Modify: `lib/shared/theme/app_motion.dart`
- Modify: `lib/shared/widgets/app_pressable/app_pressable.dart:12-22`
- Test: `test/shared/theme/app_motion_test.dart`

**Interfaces:**
- Produces: `AppScale.pressSubtle` 0.98, `AppScale.press` 0.96, `AppScale.pressStrong` 0.92, `AppScale.pop` 1.2, `AppScale.pulse` 1.12, `AppScale.swapIn` 0.8, `AppScale.dialogIn` 0.94; `AppDuration.stagger` (60 ms); `AppMotion.shakeDistance` (`double` 8.0); `AppMotion.stagger == AppDuration.stagger`.

- [ ] **Step 1: Write the failing test** — append to `test/shared/theme/app_motion_test.dart` inside `main()` (add `import 'package:flutter_bedrock/shared/theme/resources/app_scale.dart';`):

```dart
  group('motion tokens', () {
    test('stagger is on the duration scale', () {
      expect(AppDuration.stagger, const Duration(milliseconds: 60));
      expect(AppMotion.stagger, AppDuration.stagger);
    });

    test('scales and shake distance', () {
      expect(AppScale.pressSubtle, 0.98);
      expect(AppScale.press, 0.96);
      expect(AppScale.pressStrong, 0.92);
      expect(AppScale.pop, 1.2);
      expect(AppScale.pulse, 1.12);
      expect(AppScale.swapIn, 0.8);
      expect(AppScale.dialogIn, 0.94);
      expect(AppMotion.shakeDistance, 8.0);
    });
  });
```

- [ ] **Step 2: Run it to verify it fails**

Run: `flutter test --no-pub test/shared/theme/app_motion_test.dart`
Expected: compile error (`stagger`, `pop`, ... not defined).

- [ ] **Step 3: Implement**

`app_scale.dart` becomes:

```dart
/// Scale factors for transform-driven motion (never a bare literal at the
/// call site).
abstract final class AppScale {
  /// How far an `AppScaffold` shrinks when the content behind an overlay
  /// (sheet/dialog/drawer) recedes. Mirrors the loading overlay's own
  /// press-in scale.
  static const double pushedBack = 0.94;

  /// `AppPressable` press targets. Bigger targets move *less*: the eye reads
  /// apparent travel, not absolute distance.
  static const double pressSubtle = 0.98; // ~350px card    → ~3.5px
  static const double press = 0.96; // ~160px button  → ~3.2px
  static const double pressStrong = 0.92; // ~40px icon btn  → ~1.6px

  /// `AppPop`'s peak before it settles back to 1.
  static const double pop = 1.2;

  /// `AppPulse`'s peak on each beat.
  static const double pulse = 1.12;

  /// Where `AppSwap`'s incoming child starts growing from.
  static const double swapIn = 0.8;

  /// Where a dialog card starts as it enters (`AppDialogLayout`). Its own
  /// name, not [pushedBack]: the two mean different things.
  static const double dialogIn = 0.94;
}
```

`app_duration.dart`: add after `micro`:

```dart
  /// The lag between items of a staggered entrance (`AppReveal.list`). An
  /// interval, not a whole animation; shorter than [micro] on purpose.
  static const Duration stagger = Duration(milliseconds: 60);
```

`app_curve.dart`: replace the `overshoot` doc with `/// A single celebration overshoot (AppPop). Not for general enter/settle motion.`

`app_motion.dart`:
- Replace `static const Duration stagger = Duration(milliseconds: 60);` with `static const Duration stagger = AppDuration.stagger;`.
- Add, in a new section after the reveal presets:

```dart
  // ── on-demand effects ──

  /// How far `AppShake` travels each side of rest, in logical pixels.
  static const double shakeDistance = 8;
```

- Extend the class doc's bullet list with a fourth bullet:

```dart
/// * **Native controllers** drive *on-demand timed effects* fired after
///   mount (`AppShake`, `AppPop`, `AppPulse`, `AppExpand`), and
///   `AnimatedSwitcher` drives `AppSwap`. Count-up (`AppCountUp`) is Motor.
```

`app_pressable.dart`: delete the comment and the three `_scale*` constants (lines 12-16) and make `_targetFor` read the tokens:

```dart
double _targetFor(AppPressIntensity intensity) => switch (intensity) {
  AppPressIntensity.subtle => AppScale.pressSubtle,
  AppPressIntensity.moderate => AppScale.press,
  AppPressIntensity.strong => AppScale.pressStrong,
};
```

and add `import 'package:flutter_bedrock/shared/theme/resources/app_scale.dart';`.

- [ ] **Step 4: Run tests**

Run: `flutter test --no-pub test/shared/theme/app_motion_test.dart test/shared/widgets/app_pressable_test.dart test/shared/widgets/app_reveal_test.dart` → all PASS.
Run: `dart run tool/check_design_tokens.dart` → clean. `flutter analyze --fatal-infos --fatal-warnings` → no issues.

- [ ] **Step 5: Commit**

```bash
git add lib/shared/theme/resources/app_scale.dart lib/shared/theme/resources/app_duration.dart lib/shared/theme/resources/app_curve.dart lib/shared/theme/app_motion.dart lib/shared/widgets/app_pressable/app_pressable.dart test/shared/theme/app_motion_test.dart
git commit -m "feat: add motion tokens for scales, stagger and shake distance"
```

---

### Task 2: `TriggeredMotion`, `AppShake` and `AppPop`

**Files:**
- Create: `lib/shared/widgets/motion/triggered_motion.dart`, `lib/shared/widgets/motion/app_shake.dart`, `lib/shared/widgets/motion/app_pop.dart`
- Create: `lib/catalog/stories/motion/app_shake_story.dart`, `lib/catalog/stories/motion/app_pop_story.dart`
- Modify: `lib/catalog/stories/story_registry.dart` (imports + `appPopStory`, `appShakeStory` in alphabetical position in `catalogStories`)
- Test: `test/shared/widgets/motion/app_shake_test.dart`, `test/shared/widgets/motion/app_pop_test.dart`

**Interfaces:**
- Consumes: `AppMotion.shakeDistance`, `AppScale.pop`, `AppDuration.moderate`, `AppCurve.enter`, `AppCurve.overshoot` (Task 1).
- Produces: `mixin TriggeredMotion<T extends StatefulWidget> on State<T>, TickerProvider` with `Object? get trigger`, `Duration get motionDuration`, `AnimationController get controller`; `AppShake({required Object? trigger, required Widget child, Key? key})`; `AppPop({required Object? trigger, required Widget child, Key? key})`.

- [ ] **Step 1: Write the failing tests**

`test/shared/widgets/motion/app_shake_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_shake.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const box = SizedBox(key: ValueKey('box'), width: 100, height: 40);

  Widget host(Object? trigger, {bool disableAnimations = false, Widget child = box}) =>
      MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: MaterialApp(
          home: Scaffold(
            body: Center(child: AppShake(trigger: trigger, child: child)),
          ),
        ),
      );

  double x(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(const ValueKey('box'))).dx;

  testWidgets('does not play on first build', (tester) async {
    await tester.pumpWidget(host(0));
    final rest = x(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(x(tester), rest);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('plays when the trigger changes and settles at rest', (tester) async {
    await tester.pumpWidget(host(0));
    await tester.pumpAndSettle();
    final rest = x(tester);
    await tester.pumpWidget(host(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(x(tester), isNot(rest));
    await tester.pumpAndSettle();
    expect(x(tester), rest);
  });

  testWidgets('rebuilding with an equal trigger does not play', (tester) async {
    await tester.pumpWidget(host(1));
    await tester.pumpWidget(host(1));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a change mid-shake restarts it', (tester) async {
    await tester.pumpWidget(host(0));
    await tester.pumpWidget(host(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(host(2));
    await tester.pump();
    // 350 ms after the restart; without a restart it would have ended
    // 100 ms after the second change (400 ms total).
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: never moves', (tester) async {
    await tester.pumpWidget(host(0, disableAnimations: true));
    final rest = x(tester);
    await tester.pumpWidget(host(1, disableAnimations: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(x(tester), rest);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets("a replay keeps the child's state", (tester) async {
    const field = SizedBox(key: ValueKey('box'), width: 200, child: TextField());
    await tester.pumpWidget(host(0, child: field));
    await tester.enterText(find.byType(TextField), 'typed');
    await tester.pumpWidget(host(1, child: field));
    await tester.pumpAndSettle();
    expect(find.text('typed'), findsOneWidget);
  });
}
```

`test/shared/widgets/motion/app_pop_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_pop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Object? trigger, {bool disableAnimations = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Scaffold(
        body: Center(
          child: AppPop(
            trigger: trigger,
            child: const SizedBox(width: 40, height: 40),
          ),
        ),
      ),
    ),
  );

  double scale(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(of: find.byType(AppPop), matching: find.byType(Transform)),
      )
      .transform
      .getMaxScaleOnAxis();

  testWidgets('does not play on first build', (tester) async {
    await tester.pumpWidget(host(false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(scale(tester), 1.0);
  });

  testWidgets('pops above 1 when the trigger changes, then settles at 1', (
    tester,
  ) async {
    await tester.pumpWidget(host(false));
    await tester.pumpWidget(host(true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(scale(tester), greaterThan(1.05));
    await tester.pumpAndSettle();
    expect(scale(tester), closeTo(1.0, 0.0001));
  });

  testWidgets('rebuilding with an equal trigger does not play', (tester) async {
    await tester.pumpWidget(host(true));
    await tester.pumpWidget(host(true));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion: stays at rest', (tester) async {
    await tester.pumpWidget(host(false, disableAnimations: true));
    await tester.pumpWidget(host(true, disableAnimations: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(scale(tester), 1.0);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
```

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/shared/widgets/motion/` → compile errors (files missing).

- [ ] **Step 3: Implement**

`lib/shared/widgets/motion/triggered_motion.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';

/// The shared state of a one-shot motion that replays whenever its widget's
/// [trigger] changes (`AppShake`, `AppPop`).
///
/// * Never plays on the first build: the first trigger is the baseline.
/// * A change (`!=`) plays from the start, restarting a play in progress.
/// * Under reduced motion it never plays, and a play in progress stops at
///   rest (controller value 0) as soon as reduced motion turns on.
///
/// Mix in after [SingleTickerProviderStateMixin]. The controller runs 0 → 1;
/// the widget maps that progress so both 0 and 1 are the rest state.
mixin TriggeredMotion<T extends StatefulWidget> on State<T>, TickerProvider {
  /// The value whose change replays the motion (read from the widget).
  Object? get trigger;

  /// How long one play takes.
  Duration get motionDuration;

  late final AnimationController controller;
  Object? _lastTrigger;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(vsync: this, duration: motionDuration);
    _lastTrigger = trigger;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion && controller.isAnimating) controller.reset();
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = trigger;
    if (next == _lastTrigger) return;
    _lastTrigger = next;
    if (context.reduceMotion) {
      controller.reset();
    } else {
      controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}
```

`lib/shared/widgets/motion/app_shake.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/widgets/motion/triggered_motion.dart';

/// Shakes [child] side to side and settles it back, each time [trigger]
/// changes: a failed sign-in, a wrong PIN, a rejected action.
///
/// ```dart
/// AppShake(trigger: state.failedAttempts, child: form)
/// ```
///
/// * Pass a value that changes once per event. When the same event can repeat
///   (two failed sign-ins in a row), use a counter, not a bool.
/// * Never carry meaning by motion alone: always show the error text too.
///   Under reduced motion the shake does nothing.
/// * A paint-time translate: layout, hit-testing and the child's state are
///   unaffected.
class AppShake extends StatefulWidget {
  const AppShake({required this.trigger, required this.child, super.key});

  /// Replays the shake whenever it changes (`!=`). The first value never plays.
  final Object? trigger;
  final Widget child;

  @override
  State<AppShake> createState() => _AppShakeState();
}

class _AppShakeState extends State<AppShake>
    with SingleTickerProviderStateMixin, TriggeredMotion<AppShake> {
  /// +d, −d, +d/2, −d/2, rest, as fractions of the distance.
  static final Animatable<double> _offset = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 1),
    TweenSequenceItem(tween: Tween(begin: 1, end: -1), weight: 2),
    TweenSequenceItem(tween: Tween(begin: -1, end: 0.5), weight: 2),
    TweenSequenceItem(tween: Tween(begin: 0.5, end: -0.5), weight: 2),
    TweenSequenceItem(tween: Tween(begin: -0.5, end: 0), weight: 1),
  ]);

  @override
  Object? get trigger => widget.trigger;

  @override
  Duration get motionDuration => AppDuration.moderate;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    child: widget.child,
    builder: (context, child) => Transform.translate(
      offset: Offset(_offset.evaluate(controller) * AppMotion.shakeDistance, 0),
      child: child,
    ),
  );
}
```

`lib/shared/widgets/motion/app_pop.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_scale.dart';
import 'package:flutter_bedrock/shared/widgets/motion/triggered_motion.dart';

/// Pops [child] (a quick grow with an overshooting settle) each time
/// [trigger] changes: a favourite, a like, an add to cart.
///
/// ```dart
/// AppPop(
///   trigger: favouritesAdded, // only changes when one is added
///   child: AppSwap(value: isFavourite, child: AppIcon(icon)),
/// )
/// ```
///
/// Pass a value that changes only when the pop should play (a counter of
/// additions, not the toggled bool, if un-favouriting should not pop). Under
/// reduced motion the child stays at rest. Paint-time scale only.
class AppPop extends StatefulWidget {
  const AppPop({required this.trigger, required this.child, super.key});

  /// Replays the pop whenever it changes (`!=`). The first value never plays.
  final Object? trigger;
  final Widget child;

  @override
  State<AppPop> createState() => _AppPopState();
}

class _AppPopState extends State<AppPop>
    with SingleTickerProviderStateMixin, TriggeredMotion<AppPop> {
  static final Animatable<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1,
        end: AppScale.pop,
      ).chain(CurveTween(curve: AppCurve.enter)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: AppScale.pop,
        end: 1,
      ).chain(CurveTween(curve: AppCurve.overshoot)),
      weight: 60,
    ),
  ]);

  @override
  Object? get trigger => widget.trigger;

  @override
  Duration get motionDuration => AppDuration.moderate;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    child: widget.child,
    builder: (context, child) =>
        Transform.scale(scale: _scale.evaluate(controller), child: child),
  );
}
```

`lib/catalog/stories/motion/app_shake_story.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_shake.dart';

final appShakeStory = WidgetStory(
  type: AppShake,
  family: CatalogSection.motion,
  note: 'Replays when trigger changes; pair it with error text.',
  states: [
    StoryState('Play', (context) {
      var attempts = 0;
      return StatefulBuilder(
        builder: (context, setState) {
          final l = AppLocalizations.of(context);
          return storyColumn([
            AppButton(
              label: l.catalogAnimate,
              onPressed: () => setState(() => attempts++),
            ),
            AppShake(
              trigger: attempts,
              child: AppCard(child: Text(l.catalogSample)),
            ),
          ]);
        },
      );
    }),
  ],
);
```

`lib/catalog/stories/motion/app_pop_story.dart`: the same shape with `type: AppPop`, `note: 'Replays when trigger changes; a counter of additions, not a bool.'`, a state `'Play'`, and the body:

```dart
            AppPop(
              trigger: taps,
              child: Text(l.catalogSample, textAlign: TextAlign.center),
            ),
```

(the counter named `taps`; same `AppButton(label: l.catalogAnimate, ...)` above it; import `app_pop.dart` instead of `app_shake.dart` and drop the unused `app_card.dart` import).

Registry: add `import 'package:flutter_bedrock/catalog/stories/motion/app_pop_story.dart';` and `.../app_shake_story.dart';` next to the other motion imports, and `appPopStory,` (after `appPaginatedTableStory`) and `appShakeStory,` (after `appSegmentedButtonStory`) in `catalogStories`.

- [ ] **Step 4: Run tests**

Run: `flutter test --no-pub test/shared/widgets/motion/ test/catalog/` → all PASS (the catalog folder includes `story_coverage_test.dart`).
Run: `flutter analyze --fatal-infos --fatal-warnings` and `dart run tool/check_design_tokens.dart` → clean.

- [ ] **Step 5: Commit**

```bash
git add lib/shared/widgets/motion/triggered_motion.dart lib/shared/widgets/motion/app_shake.dart lib/shared/widgets/motion/app_pop.dart lib/catalog/stories/motion/app_shake_story.dart lib/catalog/stories/motion/app_pop_story.dart lib/catalog/stories/story_registry.dart test/shared/widgets/motion/app_shake_test.dart test/shared/widgets/motion/app_pop_test.dart
git commit -m "feat: add AppShake and AppPop trigger-driven motions"
```

---

### Task 3: `AppPulse`

**Files:**
- Create: `lib/shared/widgets/motion/app_pulse.dart`, `lib/catalog/stories/motion/app_pulse_story.dart`
- Modify: `lib/catalog/stories/story_registry.dart` (import + `appPulseStory` after `appProgressIndicatorStory`)
- Test: `test/shared/widgets/motion/app_pulse_test.dart`

**Interfaces:**
- Consumes: `AppScale.pulse`, `AppDuration.slow`, `AppCurve.swap`.
- Produces: `AppPulse({required bool active, required Widget child, int? repeats = 3, Key? key})`.

- [ ] **Step 1: Write the failing test** — `test/shared/widgets/motion/app_pulse_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_pulse.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host({
    required bool active,
    int? repeats = 3,
    bool disableAnimations = false,
  }) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Scaffold(
        body: Center(
          child: AppPulse(
            active: active,
            repeats: repeats,
            child: const SizedBox(width: 12, height: 12),
          ),
        ),
      ),
    ),
  );

  double scale(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(of: find.byType(AppPulse), matching: find.byType(Transform)),
      )
      .transform
      .getMaxScaleOnAxis();

  testWidgets('pulses while active and settles after the repeats', (tester) async {
    await tester.pumpWidget(host(active: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scale(tester), greaterThan(1.0));
    await tester.pumpAndSettle();
    expect(scale(tester), 1.0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('inactive: never pulses', (tester) async {
    await tester.pumpWidget(host(active: false));
    await tester.pump(const Duration(milliseconds: 300));
    expect(scale(tester), 1.0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('repeats: null runs until inactive, then eases back to 1', (
    tester,
  ) async {
    await tester.pumpWidget(host(active: true, repeats: null));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(host(active: false, repeats: null));
    await tester.pumpAndSettle();
    expect(scale(tester), 1.0);
  });

  testWidgets('false → true restarts a finished pulse', (tester) async {
    await tester.pumpWidget(host(active: true, repeats: 1));
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(active: false, repeats: 1));
    await tester.pumpWidget(host(active: true, repeats: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scale(tester), greaterThan(1.0));
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: stays still', (tester) async {
    await tester.pumpWidget(host(active: true, disableAnimations: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scale(tester), 1.0);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
```

- [ ] **Step 2: Run it to verify it fails** — `flutter test --no-pub test/shared/widgets/motion/app_pulse_test.dart` → compile error.

- [ ] **Step 3: Implement** — `lib/shared/widgets/motion/app_pulse.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_scale.dart';

/// Gently pulses [child] (scale breathing) while [active], to draw the eye
/// to a badge, an unread dot or a "new" marker.
///
/// ```dart
/// AppPulse(active: hasUnread, child: AppBadge(...))
/// ```
///
/// * At most [repeats] beats (default 3), then it rests; `null` pulses until
///   [active] turns false. Turning [active] off mid-beat eases back to rest;
///   turning it on again restarts the count.
/// * Scale only, no opacity: one beat takes 1.2 s, far under the
///   three-flashes-a-second limit.
/// * Never carry meaning by motion alone: the child needs its own semantics
///   label. Under reduced motion it stays still.
/// * Tests: an endless pulse never settles, so pump a duration rather than
///   `pumpAndSettle`; a finite one settles.
class AppPulse extends StatefulWidget {
  const AppPulse({
    required this.active,
    required this.child,
    this.repeats = 3,
    super.key,
  }) : assert(repeats == null || repeats > 0, 'repeats must be positive');

  final bool active;
  final Widget child;

  /// How many beats to play each time [active] turns on; `null` = no limit.
  final int? repeats;

  @override
  State<AppPulse> createState() => _AppPulseState();
}

class _AppPulseState extends State<AppPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  int _beats = 0;
  bool _reduce = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: AppDuration.slow)
      ..addStatusListener(_onStatus);
    _scale = Tween<double>(begin: 1, end: AppScale.pulse).animate(
      CurvedAnimation(parent: _controller, curve: AppCurve.swap),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = context.reduceMotion;
    if (_reduce) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_started && widget.active) {
      _start();
    }
    _started = true;
  }

  @override
  void didUpdateWidget(AppPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _start();
    } else if (!widget.active && oldWidget.active && _controller.value > 0) {
      _controller.reverse();
    }
  }

  void _start() {
    _beats = 0;
    if (_reduce) return;
    _controller.forward();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _controller.reverse();
    } else if (status == AnimationStatus.dismissed) {
      if (!widget.active || _reduce) return;
      _beats++;
      final repeats = widget.repeats;
      if (repeats == null || _beats < repeats) _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _scale,
    child: widget.child,
    builder: (context, child) =>
        Transform.scale(scale: _scale.value, child: child),
  );
}
```

`lib/catalog/stories/motion/app_pulse_story.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_pulse.dart';

Widget _pulseDemo({required int? repeats}) {
  var active = false;
  return StatefulBuilder(
    builder: (context, setState) {
      final l = AppLocalizations.of(context);
      return storyColumn([
        AppButton(
          label: l.catalogAnimate,
          onPressed: () => setState(() => active = !active),
        ),
        Center(
          child: AppPulse(
            active: active,
            repeats: repeats,
            child: Text(l.catalogSample),
          ),
        ),
      ]);
    },
  );
}

final appPulseStory = WidgetStory(
  type: AppPulse,
  family: CatalogSection.motion,
  note: 'Pulses while active; the button toggles active.',
  states: [
    StoryState('Three beats', (_) => _pulseDemo(repeats: 3)),
    StoryState('Until stopped', (_) => _pulseDemo(repeats: null)),
  ],
);
```

Registry: import + `appPulseStory,` after `appProgressIndicatorStory,`.

- [ ] **Step 4: Run tests** — `flutter test --no-pub test/shared/widgets/motion/app_pulse_test.dart test/catalog/` → PASS; analyze and `check_design_tokens` clean.

- [ ] **Step 5: Commit**

```bash
git add lib/shared/widgets/motion/app_pulse.dart lib/catalog/stories/motion/app_pulse_story.dart lib/catalog/stories/story_registry.dart test/shared/widgets/motion/app_pulse_test.dart
git commit -m "feat: add AppPulse attention motion"
```

---

### Task 4: `AppCountUp`

**Files:**
- Create: `lib/shared/widgets/motion/app_count_up.dart`, `lib/catalog/stories/motion/app_count_up_story.dart`
- Modify: `lib/catalog/stories/story_registry.dart` (import + `appCountUpStory` after `appContentTransitionStory`)
- Test: `test/shared/widgets/motion/app_count_up_test.dart`

**Interfaces:**
- Consumes: `AppMotion.count`, `AppMotion.resolve`.
- Produces: `AppCountUp({required num value, num? from, String Function(double value)? format, TextStyle? style, Key? key})`.

- [ ] **Step 1: Write the failing test** — `test/shared/widgets/motion/app_count_up_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_count_up.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child, {bool disableAnimations = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(home: Scaffold(body: Center(child: child))),
  );

  testWidgets('shows the value on mount without from', (tester) async {
    await tester.pumpWidget(host(const AppCountUp(value: 42)));
    expect(find.text('42'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('counts from `from` on mount and lands on the value', (tester) async {
    await tester.pumpWidget(host(const AppCountUp(value: 100, from: 0)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final mid = int.parse(tester.widget<Text>(find.byType(Text)).data!);
    expect(mid, inExclusiveRange(0, 100));
    await tester.pumpAndSettle();
    expect(find.text('100'), findsOneWidget);
  });

  testWidgets('a new value mid-count retargets', (tester) async {
    await tester.pumpWidget(host(const AppCountUp(value: 100, from: 0)));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpWidget(host(const AppCountUp(value: 50, from: 0)));
    await tester.pumpAndSettle();
    expect(find.text('50'), findsOneWidget);
  });

  testWidgets('uses format', (tester) async {
    await tester.pumpWidget(
      host(AppCountUp(value: 3, format: (v) => '${v.toStringAsFixed(1)} pts')),
    );
    expect(find.text('3.0 pts'), findsOneWidget);
  });

  testWidgets('semantics expose only the final value', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const AppCountUp(value: 100, from: 0)));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getSemantics(find.byType(AppCountUp)).label, '100');
    await tester.pumpAndSettle();
    handle.dispose();
  });

  testWidgets('reduced motion: jumps to the value', (tester) async {
    await tester.pumpWidget(
      host(const AppCountUp(value: 100, from: 0), disableAnimations: true),
    );
    await tester.pump();
    expect(find.text('100'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run it to verify it fails** — compile error.

- [ ] **Step 3: Implement** — `lib/shared/widgets/motion/app_count_up.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:motor/motor.dart';

String _round(double value) => value.round().toString();

/// A number that counts to each new [value]: totals, points, stats.
///
/// ```dart
/// AppCountUp(value: cart.total, format: (v) => currency.format(v))
/// AppCountUp(value: points, from: 0) // counts up on first show
/// ```
///
/// * Without [from], the first build shows [value]; with it, it counts from
///   [from] on mount.
/// * A new value mid-count retargets smoothly (Motor, `AppMotion.count`).
/// * Tabular figures keep digits from jittering. Screen readers hear only the
///   final formatted value. Under reduced motion it jumps to the value.
class AppCountUp extends StatelessWidget {
  const AppCountUp({
    required this.value,
    this.from,
    this.format,
    this.style,
    super.key,
  });

  final num value;
  final num? from;

  /// Formats each frame's number; default rounds to an integer.
  final String Function(double value)? format;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final format = this.format ?? _round;
    final figures = (style ?? const TextStyle()).copyWith(
      fontFeatures: [
        ...?style?.fontFeatures,
        const FontFeature.tabularFigures(),
      ],
    );
    return Semantics(
      label: format(value.toDouble()),
      excludeSemantics: true,
      child: SingleMotionBuilder(
        motion: AppMotion.resolve(context, AppMotion.count),
        value: value.toDouble(),
        from: from?.toDouble(),
        builder: (context, current, _) => Text(format(current), style: figures),
      ),
    );
  }
}
```

`lib/catalog/stories/motion/app_count_up_story.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_count_up.dart';

final appCountUpStory = WidgetStory(
  type: AppCountUp,
  family: CatalogSection.motion,
  states: [
    StoryState('Change', (context) {
      var total = 120;
      return StatefulBuilder(
        builder: (context, setState) => storyColumn([
          AppButton(
            label: AppLocalizations.of(context).catalogAnimate,
            onPressed: () => setState(() => total += 250),
          ),
          AppCountUp(
            value: total,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
        ]),
      );
    }),
    StoryState(
      'From zero',
      (context) => AppCountUp(
        value: 1280,
        from: 0,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
    ),
  ],
);
```

Registry: import + `appCountUpStory,` after `appContentTransitionStory,`.

- [ ] **Step 4: Run tests** — the new test file and `test/catalog/` PASS; analyze and token check clean.

- [ ] **Step 5: Commit**

```bash
git add lib/shared/widgets/motion/app_count_up.dart lib/catalog/stories/motion/app_count_up_story.dart lib/catalog/stories/story_registry.dart test/shared/widgets/motion/app_count_up_test.dart
git commit -m "feat: add AppCountUp animated number"
```

---

### Task 5: `AppSwap`

**Files:**
- Create: `lib/shared/widgets/motion/app_swap.dart`, `lib/catalog/stories/motion/app_swap_story.dart`
- Modify: `lib/catalog/stories/story_registry.dart` (import + `appSwapStory` after `appSwitchStory`)
- Test: `test/shared/widgets/motion/app_swap_test.dart`

**Interfaces:**
- Consumes: `AppScale.swapIn`, `AppDuration.normal`, `AppCurve.enter`/`exit`, `AppMotion.fade`.
- Produces: `AppSwap({required Object? value, required Widget child, Key? key})`.

- [ ] **Step 1: Write the failing test** — `test/shared/widgets/motion/app_swap_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_swap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Object? value, String text, {bool disableAnimations = false}) =>
      MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: MaterialApp(
          home: Scaffold(
            body: Center(child: AppSwap(value: value, child: Text(text))),
          ),
        ),
      );

  Finder scales() => find.descendant(
    of: find.byType(AppSwap),
    matching: find.byType(ScaleTransition),
  );

  testWidgets('a new value swaps with both children briefly present', (
    tester,
  ) async {
    await tester.pumpWidget(host(false, 'off'));
    await tester.pumpWidget(host(true, 'on'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('off'), findsOneWidget);
    expect(find.text('on'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('off'), findsNothing);
    expect(find.text('on'), findsOneWidget);
  });

  testWidgets('the same value updates in place without a transition', (
    tester,
  ) async {
    await tester.pumpWidget(host(1, 'first'));
    await tester.pumpWidget(host(1, 'second'));
    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('only the incoming child scales', (tester) async {
    await tester.pumpWidget(host(false, 'off'));
    await tester.pumpWidget(host(true, 'on'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.ancestor(of: find.text('on'), matching: scales()),
      findsOneWidget,
    );
    expect(
      find.ancestor(of: find.text('off'), matching: scales()),
      findsNothing,
    );
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: a micro cross-fade, no scale', (tester) async {
    await tester.pumpWidget(host(false, 'off', disableAnimations: true));
    await tester.pumpWidget(host(true, 'on', disableAnimations: true));
    await tester.pump(const Duration(milliseconds: 50));
    expect(scales(), findsNothing);
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('off'), findsNothing);
  });
}
```

- [ ] **Step 2: Run it to verify it fails** — compile error.

- [ ] **Step 3: Implement** — `lib/shared/widgets/motion/app_swap.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_scale.dart';

/// Swaps between children with a scale and fade whenever [value] changes:
/// an outlined heart turning filled, play/pause, a status icon.
///
/// ```dart
/// AppSwap(
///   value: isFavourite,
///   child: AppIcon(isFavourite ? favouriteIcon : favouriteOutlineIcon),
/// )
/// ```
///
/// The child is keyed by [value] for you, so a rebuild with the same value
/// updates in place and a new value swaps. For skeleton → content use
/// `AppContentTransition` instead. Under reduced motion it is a micro
/// cross-fade with no scale.
class AppSwap extends StatelessWidget {
  const AppSwap({required this.value, required this.child, super.key});

  /// Swaps when it changes (`==`).
  final Object? value;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduce = context.reduceMotion;
    final key = ValueKey<Object?>(value);
    return AnimatedSwitcher(
      duration: AppMotion.fade(context, AppDuration.normal),
      switchInCurve: AppCurve.enter,
      switchOutCurve: AppCurve.exit,
      transitionBuilder: (child, animation) {
        final faded = FadeTransition(opacity: animation, child: child);
        if (reduce || child.key != key) return faded;
        return ScaleTransition(
          scale: Tween<double>(begin: AppScale.swapIn, end: 1).animate(animation),
          child: faded,
        );
      },
      child: KeyedSubtree(key: key, child: child),
    );
  }
}
```

`lib/catalog/stories/motion/app_swap_story.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_swap.dart';

final appSwapStory = WidgetStory(
  type: AppSwap,
  family: CatalogSection.motion,
  note: 'Keys the child by value; a new value swaps.',
  states: [
    StoryState('Toggle', (context) {
      var on = false;
      return StatefulBuilder(
        builder: (context, setState) {
          final l = AppLocalizations.of(context);
          return storyColumn([
            AppButton(
              label: l.catalogAnimate,
              onPressed: () => setState(() => on = !on),
            ),
            Center(
              child: AppSwap(
                value: on,
                child: Text(on ? '${l.catalogSample} 2' : '${l.catalogSample} 1'),
              ),
            ),
          ]);
        },
      );
    }),
  ],
);
```

Registry: import + `appSwapStory,` after `appSwitchStory,`.

- [ ] **Step 4: Run tests** — new test file and `test/catalog/` PASS; analyze and token check clean.

- [ ] **Step 5: Commit**

```bash
git add lib/shared/widgets/motion/app_swap.dart lib/catalog/stories/motion/app_swap_story.dart lib/catalog/stories/story_registry.dart test/shared/widgets/motion/app_swap_test.dart
git commit -m "feat: add AppSwap scale-and-fade swap"
```

---

### Task 6: `AppExpand`

**Files:**
- Create: `lib/shared/widgets/motion/app_expand.dart`, `lib/catalog/stories/motion/app_expand_story.dart`
- Modify: `lib/catalog/stories/story_registry.dart` (import + `appExpandStory` before `appExpansionTileStory`)
- Test: `test/shared/widgets/motion/app_expand_test.dart`

**Interfaces:**
- Consumes: `AppDuration.normal`, `AppCurve.swap`.
- Produces: `AppExpand({required bool expanded, required Widget child, AlignmentGeometry alignment = AlignmentDirectional.topStart, Key? key})`.

Ruling recorded here: the spec names `SizeTransition`; this uses `ClipRect` + `Align(heightFactor)`, which is what `SizeTransition` does internally but also takes an `AlignmentGeometry` (RTL-aware), and is exactly how `ExpansionTile` animates. Same behaviour.

- [ ] **Step 1: Write the failing test** — `test/shared/widgets/motion/app_expand_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_expand.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(bool expanded, {bool disableAnimations = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            AppExpand(
              expanded: expanded,
              child: const SizedBox(
                height: 100,
                child: TextField(decoration: InputDecoration(labelText: 'Body')),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  double height(WidgetTester tester) =>
      tester.getSize(find.byType(AppExpand)).height;

  testWidgets('starts in its state without animating', (tester) async {
    await tester.pumpWidget(host(false));
    expect(height(tester), 0);
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TextField, skipOffstage: false), findsOneWidget);
  });

  testWidgets('animates the height when toggled', (tester) async {
    await tester.pumpWidget(host(false));
    await tester.pumpWidget(host(true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(height(tester), inExclusiveRange(0, 100));
    await tester.pumpAndSettle();
    expect(height(tester), 100);
  });

  testWidgets('a collapsed child keeps its state', (tester) async {
    await tester.pumpWidget(host(true));
    await tester.enterText(find.byType(TextField), 'kept');
    await tester.pumpWidget(host(false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(true));
    await tester.pumpAndSettle();
    expect(find.text('kept'), findsOneWidget);
  });

  testWidgets('a collapsed child is out of semantics and focus', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(true));
    expect(find.bySemanticsLabel('Body'), findsOneWidget);
    await tester.pumpWidget(host(false));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Body'), findsNothing);
    final excludeFocus = tester.widget<ExcludeFocus>(
      find.descendant(
        of: find.byType(AppExpand),
        matching: find.byType(ExcludeFocus),
      ),
    );
    expect(excludeFocus.excluding, isTrue);
    handle.dispose();
  });

  testWidgets('reduced motion: snaps', (tester) async {
    await tester.pumpWidget(host(false, disableAnimations: true));
    await tester.pumpWidget(host(true, disableAnimations: true));
    await tester.pump();
    expect(height(tester), 100);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
```

- [ ] **Step 2: Run it to verify it fails** — compile error.

- [ ] **Step 3: Implement** — `lib/shared/widgets/motion/app_expand.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';

/// Expands and collapses [child] vertically: show more, inline detail,
/// an optional section. For a list tile that expands, use `AppExpansionTile`.
///
/// ```dart
/// AppExpand(expanded: showDetails, child: details)
/// ```
///
/// * Starts in its [expanded] state without animating.
/// * The child's state is kept while collapsed. Once fully collapsed it is
///   offstage, its tickers are off, and it is out of focus traversal and
///   semantics, as `ExpansionTile` handles a closed tile.
/// * Under reduced motion it snaps.
class AppExpand extends StatefulWidget {
  const AppExpand({
    required this.expanded,
    required this.child,
    this.alignment = AlignmentDirectional.topStart,
    super.key,
  });

  final bool expanded;
  final Widget child;

  /// Where the child sits while the height is clipped.
  final AlignmentGeometry alignment;

  @override
  State<AppExpand> createState() => _AppExpandState();
}

class _AppExpandState extends State<AppExpand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _height;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppDuration.normal,
      value: widget.expanded ? 1 : 0,
    );
    _height = CurvedAnimation(parent: _controller, curve: AppCurve.swap);
  }

  @override
  void didUpdateWidget(AppExpand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    if (context.reduceMotion) {
      _controller.value = widget.expanded ? 1 : 0;
    } else if (widget.expanded) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _height,
    child: widget.child,
    builder: (context, child) {
      final closed = _controller.isDismissed;
      return ClipRect(
        child: Align(
          alignment: widget.alignment,
          heightFactor: _height.value,
          child: Offstage(
            offstage: closed,
            child: TickerMode(
              enabled: !closed,
              child: ExcludeFocus(
                excluding: closed,
                child: ExcludeSemantics(excluding: closed, child: child),
              ),
            ),
          ),
        ),
      );
    },
  );
}
```

`lib/catalog/stories/motion/app_expand_story.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_expand.dart';

final appExpandStory = WidgetStory(
  type: AppExpand,
  family: CatalogSection.motion,
  states: [
    StoryState('Toggle', (context) {
      var expanded = false;
      return StatefulBuilder(
        builder: (context, setState) {
          final l = AppLocalizations.of(context);
          return storyColumn([
            AppButton(
              label: l.catalogAnimate,
              onPressed: () => setState(() => expanded = !expanded),
            ),
            AppExpand(
              expanded: expanded,
              child: AppCard(
                child: storyColumn([
                  for (var i = 1; i <= 3; i++) Text('${l.catalogSample} $i'),
                ]),
              ),
            ),
          ]);
        },
      );
    }),
  ],
);
```

Registry: import + `appExpandStory,` before `appExpansionTileStory,`.

- [ ] **Step 4: Run tests** — new test file and `test/catalog/` PASS; analyze and token check clean.

- [ ] **Step 5: Commit**

```bash
git add lib/shared/widgets/motion/app_expand.dart lib/catalog/stories/motion/app_expand_story.dart lib/catalog/stories/story_registry.dart test/shared/widgets/motion/app_expand_test.dart
git commit -m "feat: add AppExpand expand and collapse"
```

---

### Task 7: Close the reduced-motion gaps (dialogs, scroll-to-top, splash)

**Files:**
- Modify: `lib/shared/widgets/overlays/app_dialog_motion.dart`
- Modify: `lib/shared/widgets/overlays/app_dialog.dart:52-64`
- Modify: `lib/shared/widgets/overlays/app_confirm_dialog.dart:34`, `lib/shared/widgets/overlays/app_custom_dialog.dart:22`
- Modify: `lib/features/app_gate/presentation/widgets/update_prompt.dart` (the `DialogRoute` — read it; it passes the style's fields or the style itself, change it to `AppDialogMotion.of(context)`)
- Modify: `lib/shared/widgets/layouts/app_scaffold/app_scaffold.dart:303-310`
- Modify: `lib/app/screens/splash_screen.dart`
- Test: `test/shared/widgets/overlays/app_dialog_motion_test.dart`, `test/shared/widgets/app_scaffold_scroll_to_top_test.dart`, `test/app/splash_screen_test.dart`

**Interfaces:**
- Consumes: `AppScale.dialogIn`, `AppMotion.duration`.
- Produces: `static AnimationStyle AppDialogMotion.of(BuildContext context)`; `AppDialogMotion.style` is removed (grep `AppDialogMotion.style` across `lib/` and `test/` and update every use).

Note for tests: a dialog is pushed on the root `Navigator`, above any `MediaQuery` wrapped around `home`, so these tests switch reduced motion on for the whole view with `tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true)` and `addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue)`.

- [ ] **Step 1: Write the failing tests**

`test/shared/widgets/overlays/app_dialog_motion_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog_motion.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/pump_app.dart';

void main() {
  Widget opener() => Builder(
    builder: (context) => Center(
      child: TextButton(
        onPressed: () => showAppConfirmDialog(context, title: 'T', message: 'M'),
        child: const Text('open'),
      ),
    ),
  );

  double dialogScale(WidgetTester tester) => tester
      .widget<ScaleTransition>(
        find.descendant(
          of: find.byType(AppDialogLayout),
          matching: find.byType(ScaleTransition),
        ),
      )
      .scale
      .value;

  testWidgets('AppDialogMotion.of: house timing normally, zero when reduced', (
    tester,
  ) async {
    late AnimationStyle normal;
    late AnimationStyle reduced;
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Builder(
              builder: (context) {
                normal = AppDialogMotion.of(context);
                return const SizedBox();
              },
            ),
            MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Builder(
                builder: (context) {
                  reduced = AppDialogMotion.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ],
        ),
      ),
    );
    expect(normal.duration, AppDuration.moderate);
    expect(normal.reverseDuration, AppDuration.fast);
    expect(reduced.duration, Duration.zero);
    expect(reduced.reverseDuration, Duration.zero);
  });

  testWidgets('a dialog scales in from AppScale.dialogIn normally', (tester) async {
    await pumpApp(tester, Scaffold(body: opener()));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(dialogScale(tester), lessThan(1.0));
    expect(dialogScale(tester), greaterThanOrEqualTo(AppScale.dialogIn));
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: a dialog appears at full scale at once', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, Scaffold(body: opener()));
    await tester.tap(find.text('open'));
    await tester.pump();
    expect(find.byType(AppDialogLayout), findsOneWidget);
    expect(dialogScale(tester), 1.0);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
```

`test/shared/widgets/app_scaffold_scroll_to_top_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

void main() {
  Widget page() => AppScaffold(
    title: 'Page',
    body: ListView(
      children: [for (var i = 0; i < 60; i++) SizedBox(height: 50, child: Text('$i'))],
    ),
  );

  Duration opacityDuration(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(AppScaffold),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .duration;

  testWidgets('scroll-to-top animates in normally', (tester) async {
    await pumpApp(tester, page());
    expect(opacityDuration(tester), AppDuration.normal);
  });

  testWidgets('reduced motion: scroll-to-top appears instantly', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, page());
    expect(opacityDuration(tester), Duration.zero);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
```

(If `AppScaffold` requires different constructor arguments than `title:` + `body:`, read its constructor and adapt; `find.descendant(... AnimatedOpacity)` must match exactly one widget — if the scaffold has another `AnimatedOpacity`, narrow the finder with `find.ancestor(of: find.byType(FloatingActionButton), ...)`.)

`test/app/splash_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/splash_gate.dart';
import 'package:flutter_bedrock/app/screens/splash_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

import '../support/pump_app.dart';

void main() {
  testWidgets('reduced motion: completes the gate without playing the intro', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, const SplashScreen(), settle: false);
    // The composition loads asynchronously from the asset bundle.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      final gate = ProviderScope.containerOf(
        tester.element(find.byType(SplashScreen)),
      ).read(splashGateProvider);
      if (gate.isComplete) break;
    }
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SplashScreen)),
    );
    expect(container.read(splashGateProvider).isComplete, isTrue);
    final lottie = tester.widget<Lottie>(find.byType(Lottie));
    expect(lottie.controller!.value, 1.0);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
```

(If the composition never loads in the test environment, report it as a ruling and keep the production change; do not delete the test silently.)

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/shared/widgets/overlays/app_dialog_motion_test.dart test/shared/widgets/app_scaffold_scroll_to_top_test.dart test/app/splash_screen_test.dart` → FAIL (`AppDialogMotion.of` missing; durations not zero; gate not complete / controller value not 1).

- [ ] **Step 3: Implement**

`app_dialog_motion.dart`: replace the class body (keep and update the doc: mention reduced motion):

```dart
abstract final class AppDialogMotion {
  /// The house dialog timing, or zero durations under reduced motion.
  static AnimationStyle of(BuildContext context) => AnimationStyle(
    duration: AppMotion.duration(context, AppDuration.moderate),
    reverseDuration: AppMotion.duration(context, AppDuration.fast),
    curve: AppCurve.enter,
    reverseCurve: AppCurve.exit,
  );
}
```

(add `import 'package:flutter_bedrock/shared/theme/app_motion.dart';`). Replace `AppDialogMotion.style` with `AppDialogMotion.of(context)` at every call site.

`app_dialog.dart` lines 52-64:

```dart
    final routeAnimation = ModalRoute.of(context)?.animation;
    final scale = routeAnimation == null || context.reduceMotion
        ? const AlwaysStoppedAnimation<double>(1)
        : Tween<double>(begin: AppScale.dialogIn, end: 1).animate(
            CurvedAnimation(
              parent: routeAnimation,
              curve: AppCurve.enter,
              reverseCurve: AppCurve.exit,
            ),
          );
```

(`app_dimens.dart` is already imported there, so `AppScale` resolves.)

`app_scaffold.dart` `_ScrollToTop.build`: both `duration: AppDuration.normal,` (on `AnimatedScale` and `AnimatedOpacity`) become `duration: AppMotion.duration(context, AppDuration.normal),`; import `app_motion.dart` if not already imported.

`splash_screen.dart` `_onLoaded`:

```dart
  void _onLoaded(LottieComposition composition) {
    if (_started) return;
    _started = true;
    _controller.duration = composition.duration;
    // Reduced motion: hold the intro's last frame and move on at once.
    if (context.reduceMotion) {
      _controller.value = 1;
      ref.read(splashGateProvider).markComplete();
      return;
    }
    _controller.forward().whenComplete(() {
      if (mounted) ref.read(splashGateProvider).markComplete();
    });
  }
```

- [ ] **Step 4: Run tests** — the three new files PASS; then `flutter test --no-pub test/shared test/features/app_gate test/app` PASS; analyze and token check clean.

- [ ] **Step 5: Commit**

```bash
git add lib/shared/widgets/overlays/app_dialog_motion.dart lib/shared/widgets/overlays/app_dialog.dart lib/shared/widgets/overlays/app_confirm_dialog.dart lib/shared/widgets/overlays/app_custom_dialog.dart lib/features/app_gate/presentation/widgets/update_prompt.dart lib/shared/widgets/layouts/app_scaffold/app_scaffold.dart lib/app/screens/splash_screen.dart test/shared/widgets/overlays/app_dialog_motion_test.dart test/shared/widgets/app_scaffold_scroll_to_top_test.dart test/app/splash_screen_test.dart
git commit -m "fix: honour reduced motion in dialogs, scroll-to-top and the splash"
```

(Add any other file where `AppDialogMotion.style` was replaced.)

---

### Task 8: Token guard rules for curves and flutter_animate

**Files:**
- Modify: `tool/check_design_tokens.dart`
- Modify: `docs/rules/styling.md` (two entries before "## Exceptions need a reason")
- Test: `test/tool/design_tokens_test.dart`

**Interfaces:**
- Produces: `tokenViolations(...)` additionally reports `'<file>:<line>: Curves.<name> is a raw curve; use an AppCurve token'` and `'<file>:<line>: flutter_animate is imported outside lib/shared; use the shared motion widgets (AppReveal, lib/shared/widgets/motion)'`. Signature unchanged.

- [ ] **Step 1: Write the failing tests** — in `test/tool/design_tokens_test.dart`, inside `group('flags', ...)`:

```dart
    test('a Curves reference outside the theme', () {
      expect(scan('final c = Curves.easeIn;'), [
        'lib/features/demo/demo.dart:1: Curves.easeIn is a raw curve; '
            'use an AppCurve token',
      ]);
    });

    test('a flutter_animate import outside lib/shared', () {
      expect(
        scan("import 'package:flutter_animate/flutter_animate.dart';\n"),
        [
          'lib/features/demo/demo.dart:1: flutter_animate is imported outside '
              'lib/shared; use the shared motion widgets (AppReveal, '
              'lib/shared/widgets/motion)',
        ],
      );
    });
```

In `group('allows', ...)` add to its source list: `'curve: AppCurve.enter,'` and `'// Curves.easeIn in a comment'`. And at top level:

```dart
  test('flutter_animate is allowed in lib/shared and bootstrap', () {
    const source = "import 'package:flutter_animate/flutter_animate.dart';\n";
    for (final file in [
      'lib/shared/widgets/app_reveal/app_reveal.dart',
      'lib/bootstrap.dart',
    ]) {
      expect(
        tokenViolations(
          file,
          source,
          spacing: spacing,
          radius: radius,
          iconSizes: iconSizes,
          durations: durations,
        ),
        isEmpty,
      );
    }
  });

  test('token-ok exempts a Curves reference', () {
    expect(
      scan('final c = Curves.easeIn; // token-ok: matches a native control'),
      isEmpty,
    );
  });
```

(Read the existing `allows` group first: if its sources are a `const` list iterated into tests, add the two strings to that list.)

- [ ] **Step 2: Run to verify failure** — `flutter test --no-pub test/tool/design_tokens_test.dart` → the new `flags` cases FAIL.

- [ ] **Step 3: Implement** in `tool/check_design_tokens.dart`:
- Header comment: append "curves from `AppCurve`, and flutter_animate only inside `lib/shared/` and `lib/bootstrap.dart`".
- New regexes near the others:

```dart
final _rawCurve = RegExp(r'(?<![\w.$])Curves\.(\w+)');
final _flutterAnimateImport = RegExp(
  r'''^\s*import\s+['"]package:flutter_animate/''',
);
```

- In `tokenViolations`, before `return violations;`:

```dart
  for (final match in _rawCurve.allMatches(code)) {
    report(
      match.start,
      'Curves.${match.group(1)} is a raw curve; use an AppCurve token',
    );
  }

  // Import URIs are string literals, which `code` blanks, so this reads the
  // raw lines (a commented-out import starts with `//` and never matches).
  if (!file.startsWith('lib/shared/') && file != 'lib/bootstrap.dart') {
    var offset = 0;
    for (final line in lines) {
      if (_flutterAnimateImport.hasMatch(line)) {
        report(
          offset,
          'flutter_animate is imported outside lib/shared; use the shared '
          'motion widgets (AppReveal, lib/shared/widgets/motion)',
        );
      }
      offset += line.length + 1;
    }
  }
```

(`report` computes the line from an offset into `code`; `code` has the same length and line breaks as `source`, so a raw-line offset is valid. `lib/shared/theme/` is already out of scope via `isInTokenScope`, so the curve rule never fires on `AppCurve` itself.)
- The success message in `main()`: "... icon sizes, animation durations, raw curves or stray flutter_animate imports."

`docs/rules/styling.md`: insert before `## Exceptions need a reason`:

````markdown
## Curves from AppCurve

Animation curves come from `AppCurve` (`enter`, `exit`, `swap`, `overshoot`), so every motion eases the same way. `Curves.*` is only used inside `lib/shared/theme/`, where `AppCurve` is defined.

Incorrect:

```dart
AnimatedOpacity(duration: AppDuration.normal, curve: Curves.easeIn, opacity: 1, child: child);
```

Correct:

```dart
AnimatedOpacity(duration: AppDuration.normal, curve: AppCurve.enter, opacity: 1, child: child);
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a Curves reference outside the theme`)

## Motion through shared widgets

flutter_animate has no reduced-motion awareness, so features never call `.animate()` themselves: they use `AppReveal` and the widgets in `lib/shared/widgets/motion/` (`AppShake`, `AppPop`, `AppPulse`, `AppCountUp`, `AppSwap`, `AppExpand`), which all honour reduced motion. Only `lib/shared/` and `lib/bootstrap.dart` import flutter_animate (docs/motion.md).

Incorrect:

```dart
import 'package:flutter_animate/flutter_animate.dart';

Widget build(BuildContext context) => form.animate().shake();
```

Correct:

```dart
Widget build(BuildContext context) => AppShake(trigger: failedAttempts, child: form);
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a flutter_animate import outside lib/shared`)
````

- [ ] **Step 4: Run tests** — `flutter test --no-pub test/tool/design_tokens_test.dart test/tool/docs_rulebook_test.dart` PASS (the `lib/ has no design-token violations` case proves the codebase is clean); `dart run tool/check_design_tokens.dart` clean; `dart run tool/check_rulebook.dart` OK.

- [ ] **Step 5: Commit**

```bash
git add tool/check_design_tokens.dart docs/rules/styling.md test/tool/design_tokens_test.dart
git commit -m "feat: guard raw curves and stray flutter_animate imports"
```

---

### Task 9: Login shake on a failed sign-in

**Files:**
- Modify: `lib/features/auth/presentation/screens/login_screen.dart`
- Test: `test/features/auth/login_screen_test.dart`

**Interfaces:**
- Consumes: `AppShake` (Task 2).

- [ ] **Step 1: Write the failing tests** — append to `test/features/auth/login_screen_test.dart` (reuse its `_MemoryStorage`; add imports `package:flutter/material.dart`, `package:flutter_bedrock/core/error/app_exception.dart`, `package:flutter_bedrock/core/result/result.dart`, `package:flutter_bedrock/core/session/current_user.dart`, `package:flutter_bedrock/features/auth/data/auth_providers.dart`, `package:flutter_bedrock/features/auth/domain/auth_repository.dart`, `package:flutter_bedrock/shared/widgets/forms/...` for `AppTextField` (find its path with grep), and check which are already there):

```dart
class _FailingAuth implements AuthRepository {
  @override
  FutureResult<CurrentUser> signIn(String email, String password) async =>
      const Failure(UnauthorizedException('bad credentials'));
  @override
  FutureResult<CurrentUser?> restore() => throw UnimplementedError();
  @override
  FutureResult<CurrentUser> loadCurrentUser() => throw UnimplementedError();
  @override
  FutureResult<void> signOut() => throw UnimplementedError();
}
```

and in `main()`:

```dart
  Future<void> pumpLogin(WidgetTester tester) => pumpApp(
    tester,
    const LoginScreen(),
    overrides: [
      sessionManagerProvider.overrideWithValue(SessionManager(_MemoryStorage())),
      authRepositoryProvider.overrideWithValue(_FailingAuth()),
    ],
  );

  double fieldX(WidgetTester tester) =>
      tester.getTopLeft(find.byType(AppTextField).first).dx;

  testWidgets('a failed sign-in shakes the fields and shows the error', (
    tester,
  ) async {
    await pumpLogin(tester);
    final rest = fieldX(tester);
    await tester.enterText(find.byType(TextFormField).first, 'a@b.c');
    await tester.enterText(find.byType(TextFormField).last, 'wrong');
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(fieldX(tester), isNot(rest));
    await tester.pumpAndSettle();
    expect(fieldX(tester), rest);
  });

  testWidgets('a validation failure does not shake', (tester) async {
    await pumpLogin(tester);
    final rest = fieldX(tester);
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(fieldX(tester), rest);
  });
```

(Check the sign-in button text in `lib/l10n/app_en.arb` key `loginSignIn` and the error copy; adjust the finder strings to the English ARB values. If `UnauthorizedException`'s constructor needs other arguments, read `lib/core/error/app_exception.dart`.)

Ruling recorded here: the spec's "a successful one does not" is replaced by "a validation failure does not shake": a successful sign-in navigates with `GoRouter`, which this harness has no router for, and a success never touches the shake trigger.

- [ ] **Step 2: Run to verify failure** — `flutter test --no-pub test/features/auth/login_screen_test.dart` → the shake case FAILS (fields do not move).

- [ ] **Step 3: Implement** in `login_screen.dart`:
- State: `int _failedAttempts = 0;`
- In `_signIn`'s failure branch: `setState(() { _loading = false; _error = true; _failedAttempts++; });`
- In `build`, replace the two `AppTextField`s and the `SizedBox` between them with one child:

```dart
            AppShake(
              trigger: _failedAttempts,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    controller: _email,
                    label: l.loginEmail,
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) => v == null || v.trim().isEmpty
                        ? l.loginEmailRequired
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _password,
                    label: l.loginPassword,
                    obscureText: true,
                    validator: (v) =>
                        v == null || v.isEmpty ? l.loginPasswordRequired : null,
                  ),
                ],
              ),
            ),
```

- Import `package:flutter_bedrock/shared/widgets/motion/app_shake.dart`.

- [ ] **Step 4: Run tests** — `flutter test --no-pub test/features/auth/` PASS; analyze clean.

- [ ] **Step 5: Commit**

```bash
git add lib/features/auth/presentation/screens/login_screen.dart test/features/auth/login_screen_test.dart
git commit -m "feat: shake the sign-in fields after a failed sign-in"
```

---

### Task 10: Items list → detail `Hero` (`AppTextHero`, `AppListTile.titleHeroTag`)

**Files:**
- Create: `lib/shared/widgets/motion/app_text_hero.dart`, `lib/catalog/stories/motion/app_text_hero_story.dart`
- Create: `lib/features/items/presentation/item_hero_tag.dart`
- Modify: `lib/shared/widgets/app_list_tile/app_list_tile.dart`
- Modify: `lib/features/items/presentation/screens/items_screen.dart` (`_ItemRow`)
- Modify: `lib/features/items/presentation/screens/item_detail_screen.dart`
- Modify: `lib/app/router/app_router.dart` (item route builder)
- Modify: `lib/catalog/stories/story_registry.dart` (import + `appTextHeroStory` after `appTextFieldStory`)
- Test: `test/shared/widgets/motion/app_text_hero_test.dart`, `test/features/items/item_hero_test.dart`

**Why the seed is needed (decided while planning, not deferred):** `itemProvider` is a `StreamProvider`, so the detail route's first frame is always `AsyncLoading`. A heading inside `AppAsyncView` would not exist on that frame and the `Hero` would not fly. The list therefore passes the name it already has as the route's `extra`, and the detail renders the heading above `AppAsyncView` from `loaded name ?? initialName`.

**Spec deviation recorded here:** the spec keeps `Hero` as a recipe with no shared API. A text `Hero` needs a shuttle that blends two text styles, and the list side lives inside `AppListTile` (whose `title` is a `String`), so this adds one small shared widget (`AppTextHero`, with a story) and one optional parameter (`AppListTile.titleHeroTag`).

**Interfaces:**
- Produces: `AppTextHero({required Object tag, required String text, TextStyle? style, Key? key})`; `const appTextHeroShuttleKey = ValueKey('app-text-hero-shuttle')`; `AppListTile(..., Object? titleHeroTag)`; `String itemNameHeroTag(String id)`; `ItemDetailScreen({required String id, String? initialName, Key? key})`.

- [ ] **Step 1: Write the failing tests**

`test/shared/widgets/motion/app_text_hero_test.dart`:

```dart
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

  testWidgets('reduced motion: no flight', (tester) async {
    await tester.pumpWidget(app(disableAnimations: true));
    await tester.tap(find.text('Lamp'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(appTextHeroShuttleKey), findsNothing);
    await tester.pumpAndSettle();
  });
}
```

`test/features/items/item_hero_test.dart`:

```dart
import 'package:flutter/material.dart';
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
```

(If `pumpRouter` already settles, the extra `pumpAndSettle` is harmless. If the list is not the initial screen, read `pump_router.dart`'s doc and pass `Routes.home`.)

- [ ] **Step 2: Run to verify failure** — compile errors.

- [ ] **Step 3: Implement**

`lib/shared/widgets/motion/app_text_hero.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';

/// The key of the text an [AppTextHero] flight shows (for tests).
const appTextHeroShuttleKey = ValueKey<String>('app-text-hero-shuttle');

/// A piece of text that flies between two routes as a shared element, its
/// size and weight blending from one style to the other: a list row's title
/// becoming the detail screen's heading.
///
/// ```dart
/// // List row                          // Detail screen
/// AppTextHero(tag: tag, text: name)    AppTextHero(tag: tag, text: name, style: headline)
/// ```
///
/// * Both sides use the same [tag], unique on screen.
/// * Both must exist on the routes' first frames, or nothing flies: when the
///   destination loads its data, seed it with the text the source already has.
/// * Under reduced motion the flight is off.
class AppTextHero extends StatelessWidget {
  const AppTextHero({
    required this.tag,
    required this.text,
    this.style,
    super.key,
  });

  final Object tag;
  final String text;

  /// Merged over the ambient `DefaultTextStyle`.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !context.reduceMotion,
    child: Hero(
      tag: tag,
      flightShuttleBuilder: _shuttle,
      child: Text(text, style: style),
    ),
  );

  static Widget _shuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromContext,
    BuildContext toContext,
  ) {
    TextStyle resolve(BuildContext context) {
      final hero = context.findAncestorWidgetOfExactType<AppTextHero>();
      return DefaultTextStyle.of(context).style.merge(hero?.style);
    }

    final from = resolve(fromContext);
    final to = resolve(toContext);
    // On push the animation runs 0 → 1 from → to; on pop it runs 1 → 0 with
    // from/to swapped, so order the styles to keep t = 1 on the detail side.
    final (begin, end) = direction == HeroFlightDirection.push
        ? (from, to)
        : (to, from);
    final text =
        toContext.findAncestorWidgetOfExactType<AppTextHero>()?.text ?? '';
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => Align(
        alignment: AlignmentDirectional.topStart,
        child: DefaultTextStyle(
          style: TextStyle.lerp(begin, end, animation.value)!,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          child: Text(text, key: appTextHeroShuttleKey),
        ),
      ),
    );
  }
}
```

`lib/catalog/stories/motion/app_text_hero_story.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_text_hero.dart';

final appTextHeroStory = WidgetStory(
  type: AppTextHero,
  family: CatalogSection.motion,
  note: 'Flies between routes with the same tag; see Items list → detail.',
  states: [
    StoryState(
      'Default',
      (context) => AppTextHero(
        tag: 'catalog-text-hero',
        text: AppLocalizations.of(context).catalogSample,
        style: Theme.of(context).textTheme.headlineSmall,
      ),
    ),
  ],
);
```

`app_list_tile.dart`: add `this.titleHeroTag,` to the constructor and

```dart
  /// When set, the title is an [AppTextHero] with this tag, so it can fly to
  /// a matching heading on the next route.
  final Object? titleHeroTag;
```

and build the title as `title: titleHeroTag == null ? Text(title) : AppTextHero(tag: titleHeroTag!, text: title),` (import `../motion/app_text_hero.dart` via its package path). Check `test/catalog` and any `AppListTile` golden still pass (the default path is unchanged).

`lib/features/items/presentation/item_hero_tag.dart`:

```dart
/// The shared-element tag joining an item's list title and detail heading.
String itemNameHeroTag(String id) => 'item-name-$id';
```

`items_screen.dart` `_ItemRow`: `AppListTile(title: item.name, titleHeroTag: itemNameHeroTag(item.id), ...)` and the push gains `extra: item.name,`.

`app_router.dart` item route:

```dart
        builder: (_, state) => ItemDetailScreen(
          id: state.pathParameters['id']!,
          initialName: state.extra is String ? state.extra! as String : null,
        ),
```

`item_detail_screen.dart`:
- Constructor: `const ItemDetailScreen({required this.id, this.initialName, super.key});` plus `/// The name the list already showed, so the heading (and its Hero) is there on the first frame while the item loads. Null for a deep link.` `final String? initialName;`
- `build`: compute `final value = ref.watch(provider);` and `final name = value.value?.value.name ?? widget.initialName;` (Riverpod 3: `AsyncValue.value` is null while loading or on an error without data; if the analyzer says otherwise, use the non-throwing accessor it offers). Body becomes:

```dart
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (name != null) ...[
            AppTextHero(
              tag: itemNameHeroTag(widget.id),
              text: name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Expanded(
            child: AppAsyncView<Cached<Item>>(
              value: value,
              onRetry: () => ref.invalidate(provider),
              loadingBuilder: (_) => const AppLoadingIndicator(),
              data: (entry) {
                final item = entry.value;
                return AppListView(
                  children: [
                    AppSavedDataBanner(
                      cachedAt: entry.cachedAt,
                      revalidateError: entry.revalidateError,
                      onRetry: () => ref.invalidate(provider),
                    ),
                    Text(item.description),
                    // ...the rest of the existing children unchanged, minus
                    // the old name Text and the SizedBox right after it.
                  ],
                );
              },
            ),
          ),
        ],
      ),
```

Keep every other existing child (status, edit and delete buttons, the `token-ok` gap) exactly as it is.

Registry: import + `appTextHeroStory,` after `appTextFieldStory,`.

- [ ] **Step 4: Run tests** — `flutter test --no-pub test/shared/widgets/motion/app_text_hero_test.dart test/features/items/ test/catalog/ test/app/` PASS. If `item_hero_test` shows no shuttle because the detail is pushed on the root navigator while the list sits in a shell branch navigator, STOP and report BLOCKED with the observation (do not paper over it).

- [ ] **Step 5: Commit**

```bash
git add lib/shared/widgets/motion/app_text_hero.dart lib/catalog/stories/motion/app_text_hero_story.dart lib/catalog/stories/story_registry.dart lib/shared/widgets/app_list_tile/app_list_tile.dart lib/features/items/presentation/item_hero_tag.dart lib/features/items/presentation/screens/items_screen.dart lib/features/items/presentation/screens/item_detail_screen.dart lib/app/router/app_router.dart test/shared/widgets/motion/app_text_hero_test.dart test/features/items/item_hero_test.dart
git commit -m "feat: fly the item name from the Items list to its detail heading"
```

---

### Task 11: "Motion recipes" catalog showcase

**Files:**
- Create: `lib/catalog/motion_recipes.dart`
- Modify: `lib/catalog/catalog_showcases.dart`
- Test: `test/catalog/motion_recipes_test.dart`

**Interfaces:**
- Produces: `class MotionRecipes extends StatelessWidget` (const constructor); keys `ValueKey('flip-card')`, `ValueKey('success-check')`.

- [ ] **Step 1: Write the failing test** — `test/catalog/motion_recipes_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/motion_recipes.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  Widget page({bool reduce = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: const Scaffold(body: SingleChildScrollView(child: MotionRecipes())),
  );

  testWidgets('the flip card turns to its back face', (tester) async {
    await pumpApp(tester, page());
    expect(find.text('Back'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('flip-card')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Back'), findsOneWidget);
  });

  testWidgets('reduced motion: the flip is instant', (tester) async {
    await pumpApp(tester, page(reduce: true));
    await tester.tap(find.byKey(const ValueKey('flip-card')));
    await tester.pump();
    expect(find.text('Back'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the success check redraws on demand', (tester) async {
    await pumpApp(tester, page());
    await tester.tap(find.text('Animate').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: the check is drawn at once', (tester) async {
    await pumpApp(tester, page(reduce: true));
    await tester.tap(find.text('Animate').last);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
```

- [ ] **Step 2: Run to verify failure** — compile error.

- [ ] **Step 3: Implement** — `lib/catalog/motion_recipes.dart`:

```dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';

/// Consumer-side recipes for motions the template keeps out of its shared
/// library (docs/motion.md): a flip card and a drawn success check. Copy
/// them into a feature when a product needs one.
class MotionRecipes extends StatelessWidget {
  const MotionRecipes({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: const [
      Text('Flip card: tap to flip'),
      SizedBox(height: AppSpacing.sm),
      _FlipCard(key: ValueKey('flip-card')),
      SizedBox(height: AppSpacing.lg),
      Text('Success check'),
      SizedBox(height: AppSpacing.sm),
      _SuccessCheck(key: ValueKey('success-check')),
    ],
  );
}

class _FlipCard extends StatefulWidget {
  const _FlipCard({super.key});
  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppDuration.slow,
  );
  late final Animation<double> _turn = CurvedAnimation(
    parent: _controller,
    curve: AppCurve.swap,
  );
  bool _back = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _flip() {
    setState(() => _back = !_back);
    if (context.reduceMotion) {
      _controller.value = _back ? 1 : 0;
    } else if (_back) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sample = AppLocalizations.of(context).catalogSample;
    return AnimatedBuilder(
      animation: _turn,
      builder: (context, _) {
        final angle = _turn.value * math.pi;
        final showBack = angle > math.pi / 2;
        final face = showBack
            ? Transform(
                alignment: Alignment.center,
                transform: Matrix4.rotationY(math.pi),
                child: const Text('Back'),
              )
            : Text(sample);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001) // perspective
            ..rotateY(angle),
          child: AppCard(
            onTap: _flip,
            child: SizedBox(
              height: AppSizes.flipCardHeight,
              child: Center(child: face),
            ),
          ),
        );
      },
    );
  }
}

class _SuccessCheck extends StatefulWidget {
  const _SuccessCheck({super.key});
  @override
  State<_SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<_SuccessCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppDuration.moderate,
    value: 1,
  );
  late final Animation<double> _draw = CurvedAnimation(
    parent: _controller,
    curve: AppCurve.enter,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _replay() {
    if (context.reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: SizedBox.square(
          dimension: AppIconSize.xxl,
          child: CustomPaint(
            painter: _CheckPainter(_draw, context.appColors.success),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      AppButton(
        label: AppLocalizations.of(context).catalogAnimate,
        onPressed: _replay,
      ),
    ],
  );
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.2, size.height * 0.55)
      ..lineTo(size.width * 0.42, size.height * 0.75)
      ..lineTo(size.width * 0.8, size.height * 0.3);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * progress.value), paint);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.color != color;
}
```

`AppSizes.flipCardHeight` does not exist: before using it, read `lib/shared/theme/resources/app_sizes.dart`. Do not add a product-specific token; instead use an existing `AppSizes` value of about 120-160 if one exists, otherwise `height: 140, // token-ok: recipe demo card height` on the `SizedBox` (and drop the `AppSizes` reference). Likewise confirm `AppIconSize.xxl` and `context.appColors.success` exist (they do as of planning).

`catalog_showcases.dart`: import `motion_recipes.dart` and add after "Motion engine":

```dart
  CatalogShowcase(
    family: CatalogSection.motion,
    name: 'Motion recipes',
    builder: (_) => const MotionRecipes(),
  ),
```

- [ ] **Step 4: Run tests** — `flutter test --no-pub test/catalog/` PASS; analyze, `check_design_tokens`, `check_material_icons` clean (`test/tool/shared_widget_usage_test.dart` too: `flutter test --no-pub test/tool/shared_widget_usage_test.dart`).

- [ ] **Step 5: Commit**

```bash
git add lib/catalog/motion_recipes.dart lib/catalog/catalog_showcases.dart test/catalog/motion_recipes_test.dart
git commit -m "feat: add a Motion recipes catalog showcase with a flip card and a success check"
```

---

### Task 12: Docs, CHANGELOG, roadmap and full verification

**Files:**
- Modify: `docs/motion.md` (rewrite), `docs/ui-conventions.md`, `docs/component-catalog.md` (only if it lists motion stories or showcase names), `CHANGELOG.md`, `docs/superpowers/2026-12-07-production-readiness-roadmap.md`, `lib/shared/widgets/app_reveal/app_reveal.dart` (no code change unless its doc cites the stagger literal)

- [ ] **Step 1: Rewrite `docs/motion.md`** with exactly these sections (fill each from the shipped code; every name must exist):

```markdown
# Motion

Every motion in the app comes from one vocabulary (`AppMotion`, `AppDuration`, `AppCurve`, `AppScale`) and honours the OS reduced-motion setting. Features use the shared widgets below; they never hand-roll a controller for these motions or call flutter_animate directly (`tool/check_design_tokens.dart` enforces it, docs/rules/styling.md).

## Which motion for what

| Need | Use | Fires on |
| --- | --- | --- |
| Entrance of finite content, staggered lists | `AppReveal`, `AppReveal.list` | mount |
| Press feedback | `AppPressable` (built into `AppButton`, `AppCard`, ...) | press |
| Skeleton → content | `AppContentTransition` (built into `AppAsyncView`) | child change |
| Failed validation, wrong PIN | `AppShake` | `trigger` change |
| Favourite, like, add to cart | `AppPop` | `trigger` change |
| Draw the eye to a badge or dot | `AppPulse` | while `active` |
| Totals, points, stats | `AppCountUp` | `value` change |
| Icon or state swap | `AppSwap` | `value` change |
| Show more, inline detail | `AppExpand` | `expanded` change |
| Text shared between two routes | `AppTextHero` | route push/pop |

## Engines
(Motor = response motion; flutter_animate = mount reveals inside AppReveal only; native controllers = on-demand timed effects; AnimatedSwitcher = AppSwap.)

## Triggers
(`trigger` replays on `!=`; the first value never plays; use a counter, not a bool, when the same event can repeat; example with `AppShake(trigger: state.failedAttempts, ...)`.)

## Meaning never rides on motion alone
(A shake needs error text; a pulse needs a semantics label; no flashing above three a second.)

## Reduced motion
(The table from the spec, section 3, including dialogs, scroll-to-top and the splash.)

## Recipes
### Shared element (Hero)
(AppTextHero on both sides; the first-frame rule and the `extra` seed, pointing at `items_screen.dart` / `item_detail_screen.dart` / `app_router.dart`; heroes only fly within one navigator.)
### Flip card and success check
(Point at `lib/catalog/motion_recipes.dart` and the catalog's "Motion recipes" showcase.)

## Testing motion
(Pump real durations; `hasRunningAnimations`; an endless `AppPulse` never settles so avoid `pumpAndSettle` there; finite motions settle; reduced motion with `MediaQueryData(disableAnimations: true)`, or `tester.platformDispatcher.accessibilityFeaturesTestValue` for dialogs and routes above `home`.)
```

The parenthesised lines are instructions for the prose you write, not text to copy. Remove the old counter recipe (now `AppCountUp`).

- [ ] **Step 2: `docs/ui-conventions.md`** — next to its existing link to `docs/motion.md`, add one line: "Reach for the shared motion widgets (`lib/shared/widgets/motion/`) before building an animation; docs/motion.md says which one fits."

- [ ] **Step 3: `CHANGELOG.md`** — a new top entry `## <YYYY-MM-DD HH:MM> — Motion library` using the current Kuala Lumpur time (`TZ=Asia/Kuala_Lumpur date '+%Y-%m-%d %H:%M'`), with Added (six widgets, `AppTextHero`, `AppListTile.titleHeroTag`, the recipes showcase, two guard rules, motion tokens), Changed (login shake, Items hero and detail heading above the async view, `AppDialogMotion.of` replaces `.style`, pressable scales and stagger moved to tokens), Fixed (dialogs, scroll-to-top and splash honour reduced motion).

- [ ] **Step 4: Roadmap** — in `docs/superpowers/2026-12-07-production-readiness-roadmap.md`: header status line adds "and 9 (motion library, PR #<n>)" and drops "Next: sub-project 9"; sub-project 9's section gets a "Done" note; the Status log gets an entry in the style of sub-project 7's (what shipped, spec deviations: `AppTextHero` + `titleHeroTag`, `Align(heightFactor)` instead of `SizeTransition`, the validation-failure login test, the `extra` seed made unconditional). Leave `PR #<n>` for the controller to fill after the PR opens.

- [ ] **Step 5: Full verification** — all must pass; paste the summary lines in your report:

```bash
dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver
flutter analyze --fatal-infos --fatal-warnings
flutter test --no-pub
dart run tool/check_architecture.dart
dart run tool/check_native_config.dart
dart run tool/check_design_tokens.dart
dart run tool/check_material_icons.dart
dart run tool/check_rulebook.dart
```

- [ ] **Step 6: Commit**

```bash
git add docs/motion.md docs/ui-conventions.md CHANGELOG.md docs/superpowers/2026-12-07-production-readiness-roadmap.md
git commit -m "docs: document the motion library and record sub-project 9"
```

(Add `docs/component-catalog.md` if you changed it.)

---

## After the tasks (controller)

- Emulator: `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554` → 9/9 (wake the screen first: `adb shell input keyevent KEYCODE_WAKEUP`, `adb shell wm dismiss-keyguard`).
- Final whole-branch review, fix wave, then PR, CI green, merge.
