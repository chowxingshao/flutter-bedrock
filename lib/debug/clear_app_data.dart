import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';

/// Debug action: signs out locally, then wipes the database, secure storage
/// and preferences. The caller tells the user to restart the app.
Future<void> clearAppData({
  required SessionManager session,
  required KeyValueStore store,
  required SecureStorage secureStorage,
  AppDatabase? database,
}) async {
  if (session.isAuthenticated) await session.signOut();
  await database?.wipeUserData();
  await secureStorage.clear();
  await store.clear();
}
