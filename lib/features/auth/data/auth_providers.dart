import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/features/auth/data/demo_auth_repository.dart';
import 'package:flutter_bedrock/features/auth/domain/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Overridden in bootstrap with the instance registered as the session
/// refresher; this default serves tests and the catalog.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => DemoAuthRepository(
    ref.watch(baseApiProvider),
    ref.watch(sessionManagerProvider),
  ),
);
