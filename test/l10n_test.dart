import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/localization/locale_controller.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(Locale locale) => MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Builder(
      builder: (context) => Text(AppLocalizations.of(context).settingsLanguage),
    ),
  );

  test('ships translations for every supported locale', () {
    expect(AppLocalizations.supportedLocales.length, supportedLocales.length);
  });

  testWidgets('renders Malay strings for the ms locale', (tester) async {
    await tester.pumpWidget(app(const Locale('ms')));
    await tester.pumpAndSettle();
    expect(find.text('Bahasa'), findsOneWidget);
  });

  testWidgets('renders Chinese strings for the zh locale', (tester) async {
    await tester.pumpWidget(app(const Locale('zh')));
    await tester.pumpAndSettle();
    expect(find.text('语言'), findsOneWidget);
  });
}
