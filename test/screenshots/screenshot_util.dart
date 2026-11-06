import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` (the element type of `ProviderScope.overrides`) lives here in
// Riverpod 3.x — it isn't re-exported by the main barrel.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

/// Capture both appearances of the same neutral project brand.
const Brightness _lightWorld = Brightness.light;
const Brightness _darkWorld = Brightness.dark;

/// Uses the system font and local palette for deterministic capture.
ThemeData _screenshotTheme(Brightness scheme) => AppTheme.forBrightness(scheme);

/// Renders [screen] full-frame at a phone size and writes a PNG to
/// `test/screenshots/goldens/<name>-<variant>.png` — a screenshot of the screen
/// with faked data, no login and no network.
///
/// Regenerate every screenshot in one command:
///
/// ```bash
/// flutter test --update-goldens test/screenshots
/// ```
///
/// These are *screenshots*, not pixel-regression goldens — text renders in a
/// system font, so
/// don't treat a diff as a failure; just re-run with `--update-goldens`.
///
/// NOTE: if your checkout path contains an apostrophe, `flutter test` breaks —
/// map a clean drive with `subst` first (see CLAUDE.md).
Future<void> captureScreen(
  WidgetTester tester,
  String name,
  Widget screen, {
  List<Override> overrides = const [],
  Brightness scheme = _lightWorld,
  Size size = const Size(430, 920),
  // Screens with a continuous animation (e.g. the dashboard's looping Lottie)
  // never quiesce — pass `settle: false` so we pump a bounded number of frames
  // instead of hanging in `pumpAndSettle`.
  bool settle = true,
}) async {
  // Render at 3x for crisp output; the golden PNG is size * 3 px.
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _screenshotTheme(scheme),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ),
  );

  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  final moodName = scheme == _darkWorld ? 'dark' : 'light';
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name-$moodName.png'),
  );
}

/// Captures [screen] in both [_lightWorld] and [_darkWorld], producing
/// `<name>-light.png` and `<name>-dark.png`. [buildOverrides] is called
/// per-run so any mock/state is fresh for each world.
Future<void> captureBothThemes(
  WidgetTester tester,
  String name,
  Widget screen, {
  required List<Override> Function() buildOverrides,
  Size size = const Size(400, 860),
  bool settle = true,
}) async {
  for (final scheme in [_lightWorld, _darkWorld]) {
    await captureScreen(
      tester,
      name,
      screen,
      overrides: buildOverrides(),
      scheme: scheme,
      size: size,
      settle: settle,
    );
  }
}
