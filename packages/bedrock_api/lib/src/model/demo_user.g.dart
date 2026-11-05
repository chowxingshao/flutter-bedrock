// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'demo_user.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DemoUser _$DemoUserFromJson(Map<String, dynamic> json) =>
    $checkedCreate('DemoUser', json, ($checkedConvert) {
      $checkKeys(
        json,
        requiredKeys: const ['id', 'displayName', 'email', 'roles'],
      );
      final val = DemoUser(
        id: $checkedConvert('id', (v) => v as String),
        displayName: $checkedConvert('displayName', (v) => v as String),
        email: $checkedConvert('email', (v) => v as String),
        roles: $checkedConvert(
          'roles',
          (v) => (v as List<dynamic>).map((e) => e as String).toList(),
        ),
      );
      return val;
    });

Map<String, dynamic> _$DemoUserToJson(DemoUser instance) => <String, dynamic>{
  'id': instance.id,
  'displayName': instance.displayName,
  'email': instance.email,
  'roles': instance.roles,
};
