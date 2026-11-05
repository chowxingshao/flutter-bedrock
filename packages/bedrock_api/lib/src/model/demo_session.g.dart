// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'demo_session.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DemoSession _$DemoSessionFromJson(Map<String, dynamic> json) =>
    $checkedCreate('DemoSession', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['token', 'user']);
      final val = DemoSession(
        token: $checkedConvert('token', (v) => v as String),
        user: $checkedConvert(
          'user',
          (v) => DemoUser.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

Map<String, dynamic> _$DemoSessionToJson(DemoSession instance) =>
    <String, dynamic>{'token': instance.token, 'user': instance.user.toJson()};
