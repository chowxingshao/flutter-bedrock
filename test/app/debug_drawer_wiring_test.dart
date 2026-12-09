import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_overlay.dart';
import 'package:flutter_bedrock/debug/debug_drawer_host.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_router.dart';

void main() {
  testWidgets('a prod Env never mounts the debug drawer', (tester) async {
    await pumpRouter(
      tester,
      '/home',
      overrides: [
        envProvider.overrideWithValue(
          Env.fromMap(Flavor.prod, const {
            'API_BASE_URL': 'https://api.example.com',
          }),
        ),
      ],
    );
    expect(find.byType(DebugDrawerHost), findsNothing);
    expect(find.byKey(debugDrawerButtonKey), findsNothing);
  });

  testWidgets('no loaded Env mounts nothing', (tester) async {
    await pumpRouter(
      tester,
      '/home',
      overrides: [envProvider.overrideWithValue(null)],
    );
    expect(find.byType(DebugDrawerHost), findsNothing);
    expect(find.byKey(debugDrawerButtonKey), findsNothing);
  });

  testWidgets('a dev Env mounts the host above the app gate', (tester) async {
    await pumpRouter(
      tester,
      '/home',
      overrides: [
        envProvider.overrideWithValue(Env.fromMap(Flavor.dev, const {})),
      ],
    );
    expect(find.byType(DebugDrawerHost), findsOneWidget);
    expect(find.byKey(debugDrawerButtonKey), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DebugDrawerHost),
        matching: find.byType(AppGate),
      ),
      findsOneWidget,
    );
    // PrivacyOverlay -> DebugDrawerHost -> OnlineStatusScope (spec order).
    expect(
      find.ancestor(
        of: find.byType(DebugDrawerHost),
        matching: find.byType(PrivacyOverlay),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(DebugDrawerHost),
        matching: find.byType(OnlineStatusScope),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a staging Env mounts it too', (tester) async {
    await pumpRouter(
      tester,
      '/home',
      overrides: [
        envProvider.overrideWithValue(
          Env.fromMap(Flavor.staging, const {
            'API_BASE_URL': 'https://staging.example.com',
          }),
        ),
      ],
    );
    expect(find.byType(DebugDrawerHost), findsOneWidget);
  });
}
