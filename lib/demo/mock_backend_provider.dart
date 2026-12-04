import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The in-memory demo backend, when the app runs on mocks (bootstrap
/// registers it); otherwise `null`. Used by the dev-only session actions in
/// Settings.
final mockBackendProvider = Provider<MockBackend?>(
  (ref) => getIt.isRegistered<MockBackend>() ? getIt<MockBackend>() : null,
);
