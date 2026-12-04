//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:bedrock_api/src/model/demo_user.dart';
import 'package:json_annotation/json_annotation.dart';

part 'demo_session.g.dart';

@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class DemoSession {
  /// Returns a new [DemoSession] instance.
  DemoSession({
    required this.token,

    required this.refreshToken,

    required this.user,
  });

  @JsonKey(name: r'token', required: true, includeIfNull: false)
  final String token;

  @JsonKey(name: r'refreshToken', required: true, includeIfNull: false)
  final String refreshToken;

  @JsonKey(name: r'user', required: true, includeIfNull: false)
  final DemoUser user;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DemoSession &&
          other.token == token &&
          other.refreshToken == refreshToken &&
          other.user == user;

  @override
  int get hashCode => token.hashCode + refreshToken.hashCode + user.hashCode;

  factory DemoSession.fromJson(Map<String, dynamic> json) =>
      _$DemoSessionFromJson(json);

  Map<String, dynamic> toJson() => _$DemoSessionToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }
}
