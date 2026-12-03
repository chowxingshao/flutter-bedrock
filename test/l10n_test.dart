import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/localization/locale_controller.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Message keys of an ARB file (metadata `@` keys excluded).
Set<String> keysOf(File file) =>
    (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>).keys
        .where((key) => !key.startsWith('@'))
        .toSet();

/// Keys reached only indirectly (never as `.key` in Dart source). Every entry
/// needs a comment naming where it is used. Expected to stay empty.
const _dynamicKeys = <String>{};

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

  test('every app_en.arb key is used in lib/', () {
    final source = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (file) =>
              file.path.endsWith('.dart') &&
              !file.path.replaceAll(r'\', '/').contains('lib/l10n/generated/'),
        )
        .map((file) => file.readAsStringSync())
        .join('\n');
    final unused =
        keysOf(File('lib/l10n/app_en.arb'))
            .where(
              (key) =>
                  !_dynamicKeys.contains(key) &&
                  !RegExp('\\.${RegExp.escape(key)}\\b').hasMatch(source),
            )
            .toList()
          ..sort();
    expect(
      unused,
      isEmpty,
      reason:
          'Unused ARB keys. Delete them (and their @ metadata) from every '
          'lib/l10n/app_*.arb, then run flutter gen-l10n: ${unused.join(', ')}',
    );
  });
}
