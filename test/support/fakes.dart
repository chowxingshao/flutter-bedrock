import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';

/// A fake signed-in user — pass to `currentUserProvider` overrides so screens
/// render as "logged in" without any auth flow. `roles` is an open string
/// set — adjust to whatever role values your app defines.
const fakeUser = CurrentUser(
  id: 'u1',
  email: 'user@example.test',
  displayName: 'Test User',
  roles: {'user'},
);

/// A fake signed-in admin, for role-gated UI (see `RoleGate`).
const fakeAdmin = CurrentUser(
  id: 'a1',
  email: 'admin@example.test',
  displayName: 'Admin User',
  roles: {'admin'},
);

/// `loggerProvider` reads `getIt<AppLogger>()` by default, which is never
/// registered in a widget test (no `bootstrap.dart` DI setup runs) — any
/// controller that logs directly (e.g. an SSE-stream subscriber) throws
/// `GetIt: Object/factory with type AppLogger is not registered` the moment
/// it's read. Add `loggerProvider.overrideWithValue(fakeLogger)` to a
/// screen's `overrides:` whenever its controller touches the logger.
final fakeLogger = AppLogger();
