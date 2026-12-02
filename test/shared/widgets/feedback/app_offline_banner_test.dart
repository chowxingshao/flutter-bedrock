import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_offline_banner.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/pump_app.dart';

const _message = "You're offline. Some things may not load.";

Widget _screen({required bool? online, bool show = true}) {
  final scaffold = AppScaffold(
    title: 'Title',
    showOfflineBanner: show,
    body: const Text('body'),
  );
  return online == null
      ? scaffold
      : OnlineStatusScope(isOnline: online, child: scaffold);
}

void main() {
  testWidgets('shows the banner under the app bar while offline', (
    tester,
  ) async {
    await pumpApp(tester, _screen(online: false));
    expect(find.text(_message), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(_message)).dy,
      greaterThan(tester.getBottomLeft(find.text('Title')).dy),
    );
    expect(
      tester.getTopLeft(find.text('body')).dy,
      greaterThan(tester.getBottomLeft(find.text(_message)).dy),
    );
  });

  testWidgets('banner spans the full screen width while offline', (
    tester,
  ) async {
    await pumpApp(tester, _screen(online: false));
    expect(
      tester.getSize(find.byType(AppOfflineBanner)).width,
      tester.view.physicalSize.width / tester.view.devicePixelRatio,
    );
  });

  testWidgets('banner leaves the body position and size unchanged', (
    tester,
  ) async {
    Future<(Offset, Size)> measure({required bool show}) async {
      await pumpApp(
        tester,
        OnlineStatusScope(
          isOnline: true,
          child: AppScaffold(
            title: 'T',
            showOfflineBanner: show,
            body: const Text('short'),
          ),
        ),
      );
      final f = find.text('short');
      return (tester.getTopLeft(f), tester.getSize(f));
    }

    final withBanner = await measure(show: true);
    final without = await measure(show: false);
    expect(withBanner.$1, without.$1);
    expect(withBanner.$2, without.$2);
  });

  testWidgets('hidden while online and without a scope', (tester) async {
    await pumpApp(tester, _screen(online: true));
    expect(find.text(_message), findsNothing);
    await pumpApp(tester, _screen(online: null));
    expect(find.text(_message), findsNothing);
  });

  testWidgets('respects showOfflineBanner: false', (tester) async {
    await pumpApp(tester, _screen(online: false, show: false));
    expect(find.text(_message), findsNothing);
  });

  testWidgets('is a live region so the change is announced', (tester) async {
    await pumpApp(tester, _screen(online: false));
    final semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byType(AppOfflineBanner),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(semantics.properties.liveRegion, isTrue);
  });

  testWidgets('wraps at 2x text on a narrow phone without overflow', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      _screen(online: false),
      surfaceSize: const Size(320, 640),
    );
    expect(tester.takeException(), isNull);
    expect(find.text(_message), findsOneWidget);
  });

  testWidgets('appears in the first frame under reduced motion', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(_bare(_screen(online: true)));
    await tester.pumpWidget(_bare(_screen(online: false)));
    expect(
      tester.getSize(find.byType(AppOfflineBanner)).height,
      greaterThan(20),
    );
  });

  testWidgets('animates in when motion is allowed', (tester) async {
    await tester.pumpWidget(_bare(_screen(online: true)));
    await tester.pumpWidget(_bare(_screen(online: false)));
    expect(tester.getSize(find.byType(AppOfflineBanner)).height, lessThan(1));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(AppOfflineBanner)).height,
      greaterThan(20),
    );
  });
}

/// One `pumpWidget` = one frame, unlike `pumpApp`, which also pumps 300 ms.
Widget _bare(Widget home) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.of(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);
