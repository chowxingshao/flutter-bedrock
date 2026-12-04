import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/auth/domain/auth_repository.dart';

/// Demonstration contract only. Replace this adapter for your real backend:
/// keep the shape (sign-in stores both tokens, [refresh] renews them with
/// `skipAuth` + `skipRefresh`, [restore] separates refused from transient).
class DemoAuthRepository implements AuthRepository, SessionRefresher {
  DemoAuthRepository(this.api, this.session);
  final BaseApi api;
  final SessionManager session;

  static Map<String, dynamic> get _bare => {
    ...BaseApi.skipAuth,
    ...BaseApi.skipRefresh,
  };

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
      headers: _bare,
      data: {'email': email.trim(), 'password': password},
      parser: (json) => json,
    );
    switch (result) {
      case Success(:final value):
        final user = _user(value['user']! as Json);
        await session.markAuthenticated(
          sessionToken: value['token']! as String,
          refreshToken: value['refreshToken'] as String?,
          user: user,
        );
        return Success(user);
      case Failure(:final error):
        return Failure(error);
    }
  }

  @override
  Future<void> refresh() async {
    // Captured first: tokens that arrive after a sign-out or another sign-in
    // belong to the earlier session and are dropped by updateTokens.
    final generation = session.generation;
    final refreshToken = session.refreshToken;
    if (refreshToken == null) {
      throw const UnauthorizedException('No refresh token is stored.');
    }
    final result = await api.post(
      '/auth/refresh',
      headers: _bare,
      data: {'refreshToken': refreshToken},
      parser: (json) => json,
    );
    switch (result) {
      case Success(:final value):
        await session.updateTokens(
          generation: generation,
          sessionToken: value['token']! as String,
          refreshToken: value['refreshToken'] as String?,
        );
      case Failure(:final error):
        throw error;
    }
  }

  @override
  FutureResult<CurrentUser> loadCurrentUser() async {
    final result = await api.get('/auth/me', parser: _user);
    if (result case Success(:final value)) session.setCurrentUser(value);
    return result;
  }

  @override
  FutureResult<CurrentUser?> restore() async {
    await session.restore();
    if (session.sessionToken == null) return const Success(null);
    final result = await loadCurrentUser();
    switch (result) {
      case Success(:final value):
        return Success(value);
      case Failure(:final error):
        // Offline or a server fault says nothing about the session: keep it
        // and let the reconnect loader fill the user later.
        if (!isTransientFailure(error)) await session.expireSession();
        return Failure(error);
    }
  }

  @override
  FutureResult<void> signOut() async {
    final result = await api.post<void>(
      '/auth/logout',
      headers: BaseApi.skipRefresh,
      parser: (_) {},
    );
    await session.signOut();
    return result;
  }
}
