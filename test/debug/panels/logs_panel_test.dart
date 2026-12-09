import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/debug/panels/logs_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart' hide LogLevel;

import '../support/pump_debug_panel.dart';

void main() {
  testWidgets('opens Talker with logged messages and shows the caveat', (
    tester,
  ) async {
    final logger = AppLogger()..info('hello from test');
    await pumpDebugPanel(
      tester,
      const LogsPanel(),
      overrides: [loggerProvider.overrideWithValue(logger)],
    );
    expect(find.textContaining('query strings'), findsOneWidget);
    await tester.tap(find.text('Open logs'));
    await tester.pumpAndSettle();
    expect(find.byType(TalkerScreen), findsOneWidget);
    expect(find.textContaining('hello from test'), findsWidgets);
  });
}
