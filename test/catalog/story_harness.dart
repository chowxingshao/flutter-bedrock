import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/catalog/story_pages.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The three looks every story state must build in: light, dark, and light
/// at text scale 2.
const List<(Brightness, double)> storyVariants = [
  (Brightness.light, 1),
  (Brightness.dark, 1),
  (Brightness.light, 2),
];

/// Wraps [home] in the app frame the catalog tests share: a Riverpod scope and
/// a themed, localized `MaterialApp` at [textScale].
Widget catalogTestFrame({
  required Widget home,
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) => ProviderScope(
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.forBrightness(brightness),
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: home,
  ),
);

/// Sizes the test view to a 390x844 phone at device pixel ratio 1.
void usePhoneView(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Pumps [state] in the story page's frame on a 390x844 phone. Pumps fixed
/// durations: spinners and skeletons never settle.
Future<void> pumpStoryState(
  WidgetTester tester,
  StoryState state, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) async {
  usePhoneView(tester);
  await tester.pumpWidget(
    catalogTestFrame(
      brightness: brightness,
      textScale: textScale,
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [StoryStatePreview(state: state)],
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}
