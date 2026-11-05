import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` (the element type of `ProviderScope.overrides`) lives here in
// Riverpod 3.x — it isn't re-exported by the main barrel.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

/// Pumps [widget] inside the same chrome a real screen gets at runtime — a
/// [ProviderScope] (so you can swap in fakes via [overrides]), the app theme
/// (so `context.appColors` / `context.appText` resolve), and the localization
/// delegates (so `context.l10n` resolves).
///
/// Use it to render any screen with faked providers — no login, no API:
///
/// ```dart
/// await pumpApp(
///   tester,
///   const LeaveScreen(),
///   overrides: [
///     leaveRepositoryProvider.overrideWithValue(fakeRepo),
///     currentUserProvider.overrideWithValue(fakeUser),
///   ],
/// );
/// ```
Future<void> pumpApp(
  WidgetTester tester,
  Widget widget, {
  List<Override> overrides = const [],
  Size? surfaceSize,
  bool settle = true,
}) async {
  if (surfaceSize != null) {
    // Give tall/scrolling screens room so nothing overflows and lazy lists
    // build their items (the default test window is only 800x600).
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.of(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: widget,
      ),
    ),
  );
  if (settle) {
    // Let the controllers' async `build()` resolve (loading → data).
    await tester.pumpAndSettle();
  } else {
    // For screens with an intentional continuous animation (e.g. the dashboard's
    // looping Lottie header), `pumpAndSettle` never returns — pump a bounded
    // number of frames instead, enough for overridden async providers to resolve.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
}
