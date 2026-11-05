import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/auth/domain/auth_repository.dart';

/// Demonstration contract only. Replace this adapter for your real backend.
class DemoAuthRepository implements AuthRepository {
  DemoAuthRepository(this.api, this.session);
  final BaseApi api;
  final SessionManager session;
  CurrentUser _user(Json json) => CurrentUser(
    id: json['id']! as String,
    displayName: json['displayName']! as String,
    email: json['email']! as String,
    roles: (json['roles']! as List<dynamic>).cast<String>().toSet(),
  );
  @override
  FutureResult<CurrentUser> signIn(String email, String password) async {
    final result = await api.post(
      '/auth/login',
      headers: BaseApi.skipAuth,
      data: {'email': email.trim(), 'password': password},
      parser: (json) => json,
    );
    switch (result) {
      case Success(:final value):
        final user = _user(value['user']! as Json);
        await session.markAuthenticated(
          sessionToken: value['token']! as String,
          user: user,
        );
        return Success(user);
      case Failure(:final error):
        return Failure(error);
    }
  }

  @override
  FutureResult<CurrentUser?> restore() async {
    await session.restore();
    if (session.sessionToken == null) return const Success(null);
    final result = await api.get('/auth/me', parser: _user);
    switch (result) {
      case Success(:final value):
        await session.markAuthenticated(
          sessionToken: session.sessionToken!,
          user: value,
        );
        return Success(value);
      case Failure(:final error):
        await session.signOut();
        return Failure(error);
    }
  }

  @override
  FutureResult<void> signOut() async {
    final result = await api.post<void>('/auth/logout', parser: (_) {});
    await session.signOut();
    return result;
  }
}
