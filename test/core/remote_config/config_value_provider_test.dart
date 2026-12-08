import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/config_value_provider.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';
import '../../support/remote_config_fakes.dart';

const _shown = ConfigKey<bool>('shown', true);

void main() {
  testWidgets('a widget rebuilds when its key changes, not for another', (
    tester,
  ) async {
    final source = FakeConfigSource();
    final config = CachedRemoteConfig(
      store: await storeWithConfig(),
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    var builds = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [remoteConfigProvider.overrideWithValue(config)],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              builds++;
              return Text('${ref.watchConfig(_shown)}');
            },
          ),
        ),
      ),
    );
    expect(find.text('true'), findsOneWidget);
    expect(builds, 1);

    source.next = {'other': 'x'};
    await config.refresh(force: true);
    // Riverpod schedules the rebuild on a later frame.
    await tester.pumpAndSettle();
    expect(builds, 1);

    source.next = {'other': 'x', 'shown': false};
    await config.refresh(force: true);
    // Riverpod schedules the rebuild on a later frame.
    await tester.pumpAndSettle();
    expect(find.text('false'), findsOneWidget);
    expect(builds, 2);
  });

  testWidgets('with remote config off, keys read their defaults', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => Text('${ref.watchConfig(_shown)}'),
          ),
        ),
      ),
    );
    expect(find.text('true'), findsOneWidget);
    expect(
      ProviderScope.containerOf(
        tester.element(find.text('true')),
      ).read(remoteConfigProvider),
      isA<DefaultsRemoteConfig>(),
    );
  });
}
