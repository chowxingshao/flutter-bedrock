import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The current value of one key. Rebuilds its watchers only when a fetch
/// changes that key. Prefer `ref.watchConfig(key)`, which keeps the type.
// ignore: specify_nonobvious_property_types
final configValueProvider = Provider.family<Object, ConfigKey<Object>>((
  ref,
  key,
) {
  final config = ref.watch(remoteConfigProvider);
  final subscription = config.changes.listen((names) {
    if (names.contains(key.name)) ref.invalidateSelf();
  });
  ref.onDispose(subscription.cancel);
  return config.value(key);
});

extension WatchConfig on WidgetRef {
  /// The current value of [key]; rebuilds when it changes.
  T watchConfig<T extends Object>(ConfigKey<T> key) =>
      watch(configValueProvider(key)) as T;
}
