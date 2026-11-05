import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_loading_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/loading_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('overlay appears only while LoadingController is active', (
    tester,
  ) async {
    late WidgetRef ref;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, r, _) {
              ref = r;
              return const LoadingOverlay(child: SizedBox.expand());
            },
          ),
        ),
      ),
    );

    // Hidden initially.
    expect(find.byType(AppLoadingIndicator), findsNothing);

    // show() mounts the overlay — it ramps in, so it's present from the very
    // first pumped frame (entrance starts at 0, not fully visible yet).
    ref.read(loadingControllerProvider.notifier).show();
    await tester.pump();
    expect(find.byType(AppLoadingIndicator), findsOneWidget);
    expect(find.byType(ModalBarrier), findsWidgets);

    // Reference counting: two shows need two hides.
    ref.read(loadingControllerProvider.notifier).show();
    ref.read(loadingControllerProvider.notifier).hide();
    await tester.pump();
    expect(find.byType(AppLoadingIndicator), findsOneWidget);

    // hide() only unmounts once the exit ramp settles — a bounded pump past
    // its duration, never pumpAndSettle (AppLoadingIndicator's spinner loops
    // forever, so pumpAndSettle would hang).
    ref.read(loadingControllerProvider.notifier).hide();
    await tester.pump();
    await tester.pump(AppDuration.moderate + const Duration(milliseconds: 1));
    expect(find.byType(AppLoadingIndicator), findsNothing);
  });
}
