import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

/// Pumps a debug-drawer [panel] with the app theme, localization and a
/// Navigator (panels push routes and open dialogs).
Future<void> pumpDebugPanel(
  WidgetTester tester,
  Widget panel, {
  List<Override> overrides = const [],
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.forBrightness(Brightness.light),
        darkTheme: AppTheme.forBrightness(Brightness.dark),
        themeMode: themeMode,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(body: panel),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
