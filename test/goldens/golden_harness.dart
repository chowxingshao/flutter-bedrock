import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_test/flutter_test.dart';

/// Why golden tests skip on this machine, or null to run them. Goldens are
/// compared on Linux CI only: wrapped text renders differently on Windows
/// (docs/testing.md). Pass it as `skip:` to the group around every golden
/// test; `group` accepts a reason string, `testWidgets` only a bool.
final String? goldenSkipReason = Platform.isLinux
    ? null
    : 'Goldens are compared on Linux CI only; see docs/testing.md';

/// Pumps [widget] for a golden: fixed logical size, DPR 1, text scale 1,
/// English, and flutter_test's default FlutterTest font (identical on every
/// OS). Match the result with `find.byType(MaterialApp)`.
Future<void> pumpGolden(
  WidgetTester tester,
  Widget widget, {
  Brightness brightness = Brightness.light,
  Size size = const Size(360, 240),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.forBrightness(brightness),
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(child: widget),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
