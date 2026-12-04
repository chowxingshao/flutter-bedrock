import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/features/auth/data/auth_user_loader.dart';
import 'package:flutter_bedrock/features/auth/domain/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _Repo implements AuthRepository {
  _Repo(this.session);
  final SessionManager session;
  int loads = 0;
  Completer<void>? gate;
  static const user = CurrentUser(id: '1', displayName: 'Ana');

  @override
  FutureResult<CurrentUser> loadCurrentUser() async {
    loads++;
    if (gate != null) await gate!.future;
    session.setCurrentUser(user);
    return const Success(user);
  }

  @override
  FutureResult<CurrentUser?> restore() => throw UnimplementedError();
  @override
  FutureResult<CurrentUser> signIn(String e, String p) =>
      throw UnimplementedError();
  @override
  FutureResult<void> signOut() => throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionManager session;
  late _Repo repo;
  late StreamController<bool> online;
  late ProviderContainer container;

  setUp(() async {
    session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
    // Simulate an offline restore: authenticated, user unknown.
    await session.restore();
    repo = _Repo(session);
    online = StreamController<bool>();
    container = ProviderContainer(
      overrides: [
        sessionManagerProvider.overrideWithValue(session),
        authRepositoryProvider.overrideWithValue(repo),
        onlineStatusProvider.overrideWith((ref) => online.stream),
      ],
    );
    container.listen(authUserLoaderProvider, (_, _) {});
  });

  tearDown(() async {
    container.dispose();
    await online.close();
  });

  test('loads the user when the connection returns', () async {
    online.add(false);
    await pumpEventQueue();
    online.add(true);
    await pumpEventQueue();

    expect(repo.loads, 1);
    expect(session.currentUser, _Repo.user);
  });

  test('loads the user on app resume', () async {
    // Step through the states so onResume fires.
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged,
    );
    await pumpEventQueue();

    expect(repo.loads, 1);
  });

  test('does nothing once the user is known', () async {
    session.setCurrentUser(_Repo.user);
    online
      ..add(false)
      ..add(true);
    await pumpEventQueue();

    expect(repo.loads, 0);
  });

  test('overlapping triggers start one load', () async {
    repo.gate = Completer<void>();
    final loader = container.read(authUserLoaderProvider);
    unawaited(loader.maybeLoad());
    unawaited(loader.maybeLoad());
    repo.gate!.complete();
    await pumpEventQueue();

    expect(repo.loads, 1);
  });
}
