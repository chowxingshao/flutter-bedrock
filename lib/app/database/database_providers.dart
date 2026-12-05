import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The local database, or `null` when ENABLE_DATABASE is off (or the startup
/// wipe failed). Features fall back to the network when it is `null`.
final appDatabaseProvider = Provider<AppDatabase?>(
  (ref) => getIt.isRegistered<AppDatabase>() ? getIt<AppDatabase>() : null,
);
