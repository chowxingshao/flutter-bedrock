import 'package:flutter/foundation.dart';

/// A typed remote-config value with its local default. [T] is `bool`, `int`,
/// `double` or `String`.
///
/// Each feature declares its keys in its own folder:
///
/// ```dart
/// abstract final class ItemsConfig {
///   static const createEnabled = ConfigKey<bool>('items_create_enabled', true);
/// }
/// ```
///
/// Read one in a widget with `ref.watchConfig(ItemsConfig.createEnabled)`.
/// Names follow [isValidName]; a test should check the keys a feature
/// declares.
@immutable
class ConfigKey<T extends Object> {
  const ConfigKey(this.name, this.defaultValue);

  final String name;
  final T defaultValue;

  static final RegExp _name = RegExp(r'^[a-z][a-z0-9_]{0,63}$');

  /// Whether [name] is a valid key name (snake_case, at most 64 characters).
  static bool isValidName(String name) => _name.hasMatch(name);

  /// [raw] as a [T], or `null` when it is not one. An `int` is accepted for a
  /// `double` key. Uses this key's own [T], so it type-checks correctly even
  /// when the key is held as a `ConfigKey<Object>`.
  T? cast(Object? raw) {
    if (raw is T) return raw;
    if (raw is int && defaultValue is double) return raw.toDouble() as T;
    return null;
  }

  @override
  bool operator ==(Object other) => other is ConfigKey && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'ConfigKey($name)';
}
