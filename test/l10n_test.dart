import 'dart:convert';
import 'dart:io';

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

  test('every ARB file has the same message keys as app_en.arb', () {
    Set<String> keysOf(File file) =>
        (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>).keys
            .where((key) => !key.startsWith('@'))
            .toSet();
    final arbs = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.arb'))
        .toList();
    final english = keysOf(
      arbs.singleWhere((f) => f.path.endsWith('app_en.arb')),
    );
    final problems = <String>[];
    for (final arb in arbs) {
      final keys = keysOf(arb);
      final missing = english.difference(keys);
      final extra = keys.difference(english);
      if (missing.isNotEmpty) {
        problems.add('${arb.path} is missing: ${missing.join(', ')}');
      }
      if (extra.isNotEmpty) {
        problems.add(
          '${arb.path} has keys app_en.arb lacks: ${extra.join(', ')}',
        );
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
