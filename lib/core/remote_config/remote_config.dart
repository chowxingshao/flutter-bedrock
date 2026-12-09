import 'dart:async';
import 'dart:convert';

import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';

/// Typed values that can change without a release
/// (docs/product-services.md). Read them in widgets with
/// `ref.watchConfig(key)`; read the service through `remoteConfigProvider`.
abstract interface class RemoteConfig {
  /// `false` for [DefaultsRemoteConfig] (`ENABLE_REMOTE_CONFIG=false`).
  bool get isEnabled;

  /// The current value of [key], or its default.
  T value<T extends Object>(ConfigKey<T> key);

  /// Every current value by key (read-only). Empty while disabled.
  Map<String, Object?> get values;

  /// When values were last fetched; `null` if never or while disabled.
  DateTime? get lastFetchedAt;

  /// The names whose value changed, after each successful fetch.
  Stream<Set<String>> get changes;

  /// Called once after the first frame: fetches in the background.
  Future<void> start();

  /// Called on resume: fetches when the refresh interval has passed or the
  /// last fetch failed.
  Future<void> onResume();

  /// Fetches now when [force] is set or a fetch is due.
  Future<void> refresh({bool force = false});
}

/// `ENABLE_REMOTE_CONFIG=false`: every key reads its default.
class DefaultsRemoteConfig implements RemoteConfig {
  const DefaultsRemoteConfig();

  @override
  bool get isEnabled => false;

  @override
  Map<String, Object?> get values => const {};

  @override
  DateTime? get lastFetchedAt => null;

  @override
  T value<T extends Object>(ConfigKey<T> key) => key.defaultValue;

  @override
  Stream<Set<String>> get changes => const Stream.empty();

  @override
  Future<void> start() async {}

  @override
  Future<void> onResume() async {}

  @override
  Future<void> refresh({bool force = false}) async {}
}

/// Serves the last fetched values (read synchronously at construction, so
/// the first frame already sees them) and replaces them after each
/// successful fetch. With no source, it serves cached values and defaults.
class CachedRemoteConfig implements RemoteConfig {
  CachedRemoteConfig({
    required KeyValueStore store,
    required AppLogger logger,
    RemoteConfigSource? source,
    Duration refreshInterval = const Duration(minutes: 720),
    Duration timeout = const Duration(seconds: 10),
    DateTime Function() now = DateTime.now,
  }) : _store = store,
       _logger = logger,
       _source = source,
       _refreshInterval = refreshInterval,
       _timeout = timeout,
       _now = now {
    _values = _readCache();
  }

  final KeyValueStore _store;
  final AppLogger _logger;
  final RemoteConfigSource? _source;
  final Duration _refreshInterval;
  final Duration _timeout;
  final DateTime Function() _now;
  final StreamController<Set<String>> _changes =
      StreamController<Set<String>>.broadcast();

  /// Keys already warned about since the last applied fetch.
  final Set<String> _warned = {};
  late Map<String, Object?> _values;

  /// Incremented by every fetch; a result whose epoch is stale is dropped.
  int _epoch = 0;
  bool _lastFailed = false;

  @override
  bool get isEnabled => true;

  @override
  Map<String, Object?> get values => Map.unmodifiable(_values);

  @override
  DateTime? get lastFetchedAt => DateTime.tryParse(
    _store.getString(PrefKeys.remoteConfigFetchedAt) ?? '',
  );

  @override
  Stream<Set<String>> get changes => _changes.stream;

  @override
  T value<T extends Object>(ConfigKey<T> key) {
    final raw = _values[key.name];
    if (raw == null) return key.defaultValue;
    final typed = key.cast(raw);
    if (typed != null) return typed;
    if (_warned.add(key.name)) {
      _logger.warning(
        'Remote config ${key.name} is not a '
        '${key.defaultValue.runtimeType}; using its default',
      );
    }
    return key.defaultValue;
  }

  @override
  Future<void> start() => refresh(force: true);

  @override
  Future<void> onResume() => refresh();

  @override
  Future<void> refresh({bool force = false}) async {
    final source = _source;
    if (source == null) return;
    if (!force && !_due) return;
    final epoch = ++_epoch;
    final Map<String, Object?> fetched;
    try {
      fetched = await source.fetch().timeout(_timeout);
    } on Object catch (error) {
      if (epoch != _epoch) return;
      _lastFailed = true;
      _logger.info(
        'Remote config fetch failed; keeping cached values',
        context: {'error': error.runtimeType.toString()},
      );
      return;
    }
    if (epoch != _epoch) return;
    _lastFailed = false;
    final clean = <String, Object>{
      for (final MapEntry(:key, :value) in fetched.entries)
        if (value case final Object v when v is String || v is num || v is bool)
          key: v,
    };
    _apply(clean);
    await _store.setString(PrefKeys.remoteConfigValues, jsonEncode(clean));
    await _store.setString(
      PrefKeys.remoteConfigFetchedAt,
      _now().toUtc().toIso8601String(),
    );
  }

  /// Closes [changes]. Called by `disposeDependencies`.
  Future<void> dispose() => _changes.close();

  bool get _due {
    if (_lastFailed) return true;
    final at = DateTime.tryParse(
      _store.getString(PrefKeys.remoteConfigFetchedAt) ?? '',
    );
    return at == null || !_now().isBefore(at.add(_refreshInterval));
  }

  void _apply(Map<String, Object> next) {
    final changed = {
      ..._values.keys,
      ...next.keys,
    }.where((name) => _values[name] != next[name]).toSet();
    _values = next;
    _warned.clear();
    if (changed.isNotEmpty && !_changes.isClosed) _changes.add(changed);
  }

  Map<String, Object?> _readCache() {
    final raw = _store.getString(PrefKeys.remoteConfigValues);
    if (raw == null) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Falls through to the warning below.
    }
    _logger.warning('Ignored an unreadable remote config cache');
    return const {};
  }
}
