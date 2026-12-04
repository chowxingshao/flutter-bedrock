import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';

abstract interface class AuthRepository {
  FutureResult<CurrentUser> signIn(String email, String password);

  /// Restores a stored session at startup. A refused session is expired; a
  /// transient failure keeps it with the user unknown (see [loadCurrentUser]).
  FutureResult<CurrentUser?> restore();

  /// Fetches the signed-in user and stores it on the session.
  FutureResult<CurrentUser> loadCurrentUser();

  FutureResult<void> signOut();
}
