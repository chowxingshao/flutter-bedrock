import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_saved_data_banner.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/pump_app.dart';

void main() {
  final at = DateTime(2026, 1, 2, 9, 30);

  testWidgets('shows the saved time and retries when a refresh failed', (
    tester,
  ) async {
    var retried = 0;
    await pumpApp(
      tester,
      AppSavedDataBanner(
        cachedAt: at,
        revalidateError: const NetworkException('offline'),
        onRetry: () => retried++,
      ),
    );
    expect(find.textContaining('Showing saved data from'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, 1);
  });

  testWidgets('shows while offline even without a failed refresh', (
    tester,
  ) async {
    await pumpApp(
      tester,
      OnlineStatusScope(
        isOnline: false,
        child: AppSavedDataBanner(
          cachedAt: at,
          revalidateError: null,
          onRetry: () {},
        ),
      ),
    );
    expect(find.textContaining('Showing saved data from'), findsOneWidget);
  });

  testWidgets('hidden for network data, and for cached data while online', (
    tester,
  ) async {
    await pumpApp(
      tester,
      Column(
        children: [
          AppSavedDataBanner(
            cachedAt: null,
            revalidateError: const NetworkException('x'),
            onRetry: () {},
          ),
          AppSavedDataBanner(
            cachedAt: at,
            revalidateError: null,
            onRetry: () {},
          ),
        ],
      ),
    );
    expect(find.textContaining('Showing saved data'), findsNothing);
  });

  testWidgets('lays out with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      AppSavedDataBanner(
        cachedAt: at,
        revalidateError: const NetworkException('x'),
        onRetry: () {},
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
