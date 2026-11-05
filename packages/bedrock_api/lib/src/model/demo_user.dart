//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

part 'demo_user.g.dart';

@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class DemoUser {
  /// Returns a new [DemoUser] instance.
  DemoUser({
    required this.id,

    required this.displayName,

    required this.email,

    required this.roles,
  });

  @JsonKey(name: r'id', required: true, includeIfNull: false)
  final String id;

  @JsonKey(name: r'displayName', required: true, includeIfNull: false)
  final String displayName;

  @JsonKey(name: r'email', required: true, includeIfNull: false)
  final String email;

  @JsonKey(name: r'roles', required: true, includeIfNull: false)
  final List<String> roles;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DemoUser &&
          other.id == id &&
          other.displayName == displayName &&
          other.email == email &&
          other.roles == roles;

  @override
  int get hashCode =>
      id.hashCode + displayName.hashCode + email.hashCode + roles.hashCode;

  factory DemoUser.fromJson(Map<String, dynamic> json) =>
      _$DemoUserFromJson(json);

  Map<String, dynamic> toJson() => _$DemoUserToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }
}
