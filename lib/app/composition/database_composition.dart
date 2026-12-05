import 'package:drift/drift.dart' show QueryExecutor;
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';

/// Opens the local database when [enabled] and registers it in GetIt (closed
/// by `disposeDependencies`). Call before `composeAuth`, so a restore that
/// expires the session already wipes.
///
/// - A wipe left unfinished by an earlier run ([PrefKeys.databaseWipePending])
///   runs before anything can read the data. If it fails, this launch runs
///   without the database (returns `null`) and the next launch tries again.
/// - With [authEnabled], every session end wipes all user data.
///
/// Returns `null` without constructing anything when [enabled] is false.
Future<AppDatabase?> composeDatabase({
  required bool enabled,
  required bool authEnabled,
  required SessionManager session,
  required KeyValueStore store,
  required AppLogger logger,
  QueryExecutor? executor,
}) async {
  if (!enabled) return null;
  final database = AppDatabase(executor);
  if (store.getBool(PrefKeys.databaseWipePending) ?? false) {
    try {
      await _wipe(database, store);
    } on Object catch (error, stackTrace) {
      logger.handle(
        error,
        stackTrace,
        message: 'Pending database wipe failed; running without the database',
      );
      await database.close();
      return null;
    }
  }
  VoidCallback? unregister;
  if (authEnabled) {
    unregister = session.addSessionEndHook((_) async {
      try {
        await _wipe(database, store);
      } on Object catch (error, stackTrace) {
        logger.handle(
          error,
          stackTrace,
          message: 'Database wipe failed; retried at next launch',
        );
      }
    });
  }
  getIt.registerSingleton<AppDatabase>(
    database,
    dispose: (db) async {
      unregister?.call();
      await db.close();
    },
  );
  return database;
}

Future<void> _wipe(AppDatabase database, KeyValueStore store) async {
  await store.setBool(PrefKeys.databaseWipePending, value: true);
  await database.wipeUserData();
  await store.remove(PrefKeys.databaseWipePending);
}
