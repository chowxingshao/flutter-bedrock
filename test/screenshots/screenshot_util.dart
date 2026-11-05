import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_color_scheme.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_variant.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` (the element type of `ProviderScope.overrides`) lives here in
// Riverpod 3.x — it isn't re-exported by the main barrel.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

/// The two worlds screenshots are captured in — one light, one hue-neutral
/// dark — standing in for "light mode"/"dark mode" now that there's no
/// separate brightness axis. Golden filenames keep using `-light`/`-dark` (see
/// [captureScreen]) for continuity with the existing goldens.
const AppColorScheme _lightWorld = AppColorScheme.sage;
const AppColorScheme _darkWorld = AppColorScheme.charcoal;

/// The app theme, but with **no custom font** — the real theme uses a Google
/// Font, which google_fonts tries to fetch over the network; under
/// `flutter test` there's no network, so it throws and breaks capture.
/// Building the spec with `fontFamily: null` uses the platform default font and
/// never touches google_fonts. Colours/layout are identical to production.
ThemeData _screenshotTheme(AppColorScheme scheme) =>
    AppTheme.build(AppThemeSpec(colors: scheme.colors));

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
/// fallback font (the app's Google Font isn't fetched under `flutter test`), so
/// don't treat a diff as a failure; just re-run with `--update-goldens`.
///
/// NOTE: if your checkout path contains an apostrophe, `flutter test` breaks —
/// map a clean drive with `subst` first (see CLAUDE.md).
Future<void> captureScreen(
  WidgetTester tester,
  String name,
  Widget screen, {
  List<Override> overrides = const [],
  AppColorScheme scheme = _lightWorld,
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

  // Cosmetic RenderFlex overflows are expected here: the fallback font is wider
  // than the app's real font, so rows that fit in production can overflow at
  // this test width. Swallow those (they'd otherwise fail capture during pump)
  // while still surfacing any other error.
  final priorOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().toLowerCase().contains('overflow')) return;
    priorOnError?.call(details);
  };

  try {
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
  } finally {
    FlutterError.onError = priorOnError;
  }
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
