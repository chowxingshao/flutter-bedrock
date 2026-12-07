import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_build_error_view.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
import 'package:flutter_test/flutter_test.dart';

class _Throws extends StatelessWidget {
  const _Throws();
  @override
  Widget build(BuildContext context) => throw StateError('build failed');
}

Widget _app(Widget home, {Locale locale = const Locale('en')}) => MaterialApp(
  theme: AppTheme.of(),
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

/// Runs [body] with the friendly builder installed, always restoring
/// Flutter's builder afterwards.
Future<void> _withBuilder(
  Future<void> Function() body, {
  bool verbose = false,
}) async {
  final original = ErrorWidget.builder;
  try {
    installErrorWidgetBuilder(verbose: verbose);
    await body();
  } finally {
    ErrorWidget.builder = original;
  }
}

void main() {
  testWidgets('an unbounded-height slot shrink-wraps without error', (
    tester,
  ) async {
    for (final host in <Widget>[
      ListView(children: const [AppBuildErrorView()]),
      const SingleChildScrollView(
        child: Column(children: [AppBuildErrorView()]),
      ),
    ]) {
      await tester.pumpWidget(_app(host));
      expect(tester.takeException(), isNull);
      expect(
        find.text("This part of the screen couldn't be shown."),
        findsOneWidget,
      );
    }
  });

  testWidgets('content is vertically centered in a roomy slot', (tester) async {
    await tester.pumpWidget(
      _app(
        const Align(
          alignment: Alignment.topCenter,
          // token-ok: a slot taller than the content
          child: SizedBox(height: 600, child: AppBuildErrorView()),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final content = tester.getRect(find.byType(AppErrorView));
    final slot = tester.getRect(find.byType(AppBuildErrorView));
    expect((content.center.dy - slot.center.dy).abs(), lessThan(2));
  });

  testWidgets('a short slot at 2x text scrolls instead of overflowing', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: _app(
          const Align(
            alignment: Alignment.topCenter,
            // token-ok: a slot shorter than the 2x-text content
            child: SizedBox(height: 260, child: AppBuildErrorView()),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('release: a build error shows the localized friendly view', (
    tester,
  ) async {
    await _withBuilder(() async {
      await tester.pumpWidget(_app(const _Throws()));
      expect(tester.takeException(), isA<StateError>());
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(
        find.text("This part of the screen couldn't be shown."),
        findsOneWidget,
      );
      expect(find.textContaining('build failed'), findsNothing);
    });
  });

  testWidgets('release: the friendly view follows the locale', (tester) async {
    await _withBuilder(() async {
      await tester.pumpWidget(
        _app(const _Throws(), locale: const Locale('zh')),
      );
      expect(tester.takeException(), isA<StateError>());
      expect(find.text('无法显示此部分内容。'), findsOneWidget);
    });
  });

  testWidgets("debug: Flutter's detailed ErrorWidget is kept", (tester) async {
    await _withBuilder(verbose: true, () async {
      await tester.pumpWidget(_app(const _Throws()));
      expect(tester.takeException(), isA<StateError>());
      expect(find.byType(ErrorWidget), findsOneWidget);
      expect(find.byType(AppBuildErrorView), findsNothing);
    });
  });

  testWidgets('renders without MaterialApp or Directionality', (tester) async {
    await tester.pumpWidget(const AppBuildErrorView());
    expect(tester.takeException(), isNull);
    expect(find.text(AppBuildErrorView.fallbackTitle), findsOneWidget);
  });

  testWidgets('a tight slot shows only the icon, without overflow', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _withBuilder(() async {
      await tester.pumpWidget(
        _app(
          const Scaffold(
            body: Column(
              children: [
                SizedBox(height: 48, child: _Throws()),
                Text('below'),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isA<StateError>());
      expect(find.text('Something went wrong'), findsNothing);
      expect(find.bySemanticsLabel('Something went wrong'), findsOneWidget);
      expect(find.text('below'), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  });
}
