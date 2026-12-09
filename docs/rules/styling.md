# Styling rules

Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for. Token values live in `lib/shared/theme/resources/`; this page shows how to use them. The guard covers `lib/` outside `lib/shared/theme`, generated code and l10n output. `0` is allowed, and literals inside comments and strings are ignored. Fixed `SizedBox(width/height)` dimensions count as spacing, so a deliberate dimension needs `// token-ok: <reason>` (see Exceptions below).

## Spacing from AppSpacing

Gaps and padding come from the scale (xs 4, sm 8, md 16, lg 24, xl 32, xxl 48), so a density change is one edit.

Incorrect:

```dart
const SizedBox(height: 16);
padding: const EdgeInsets.symmetric(vertical: 12),
```

Correct:

```dart
const SizedBox(height: AppSpacing.md);
padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a numeric SizedBox gap and names the token`) (case `an off-scale value inside a multi-line EdgeInsets call`)

## Radius from AppRadius

Corner radii come from `AppRadius` (sm 4, md 12, lg 16, xl 32, pill 999) or the shared component's own shape.

Incorrect:

```dart
borderRadius: BorderRadius.circular(12),
```

Correct:

```dart
borderRadius: BorderRadius.circular(AppRadius.md),
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `radius literals`)

## Semantic colours, never raw

Colours come from `context.appColors`, so dark mode and a rebrand need no screen change. `Colors.transparent` is the only raw colour allowed.

Incorrect:

```dart
color: Colors.grey,
color: const Color(0xFF64748B),
```

Correct:

```dart
color: context.appColors.textSecondary,
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `raw colours`)

## Font sizes from the text styles

Text sizes come from `AppTextStyles` (`context.appText`) or `Theme.of(context).textTheme`, so typography stays consistent and respects the theme.

Incorrect:

```dart
Text(title, style: const TextStyle(fontSize: 18));
```

Correct:

```dart
Text(title, style: Theme.of(context).textTheme.titleMedium);
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a numeric fontSize`)

## Icon sizes from AppIconSize

Icon sizes come from `AppIconSize` (xs 14, sm 18, md 24, lg 32, xl 48, xxl 64).

Incorrect:

```dart
AppIcon(AppIcons.home, size: 24);
```

Correct:

```dart
AppIcon(AppIcons.home, size: AppIconSize.md);
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a numeric icon size and names the token`)

## Animation durations from AppDuration

`duration:`, `reverseDuration:`, `transitionDuration:` and `reverseTransitionDuration:` take an `AppDuration` token (micro 100, fast 150, normal 250, moderate 400, slow 600 ms). Timeouts, debounce and retry delays are not animation and are not covered, but the guard keys on the parameter name, so a non-animation `duration:` such as `SnackBar(duration: Duration(seconds: 4))` is flagged and takes `// token-ok: <reason>`.

Incorrect:

```dart
AnimatedOpacity(duration: const Duration(milliseconds: 250), opacity: 1, child: child);
```

Correct:

```dart
AnimatedOpacity(duration: AppDuration.normal, opacity: 1, child: child);
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `an animation Duration literal`)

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

## Exceptions need a reason

When a value is deliberately off the scale, put `// token-ok: <reason>` on the same line or the line above. A marker without a reason is itself a violation. Prefer adding a token when the value will be reused.

Incorrect:

```dart
const SizedBox(height: 12), // token-ok
```

Correct:

```dart
const SizedBox(height: 12), // token-ok: matches the brand spec's 12 px gap
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a token-ok marker without a reason`)
