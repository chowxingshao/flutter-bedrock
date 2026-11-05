import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';

abstract interface class AuthRepository {
  FutureResult<CurrentUser> signIn(String email, String password);
  FutureResult<CurrentUser?> restore();
  FutureResult<void> signOut();
}
