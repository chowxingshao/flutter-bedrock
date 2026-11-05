// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'item_draft.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ItemDraft _$ItemDraftFromJson(Map<String, dynamic> json) =>
    $checkedCreate('ItemDraft', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['name']);
      final val = ItemDraft(
        name: $checkedConvert('name', (v) => v as String),
        description: $checkedConvert('description', (v) => v as String? ?? ''),
        status: $checkedConvert(
          'status',
          (v) => $enumDecodeNullable(
            _$ItemDraftStatusEnumEnumMap,
            v,
            unknownValue: ItemDraftStatusEnum.unknownDefaultOpenApi,
          ),
        ),
      );
      return val;
    });

Map<String, dynamic> _$ItemDraftToJson(ItemDraft instance) => <String, dynamic>{
  'name': instance.name,
  'description': ?instance.description,
  'status': ?_$ItemDraftStatusEnumEnumMap[instance.status],
};

const _$ItemDraftStatusEnumEnumMap = {
  ItemDraftStatusEnum.active: 'active',
  ItemDraftStatusEnum.archived: 'archived',
  ItemDraftStatusEnum.unknownDefaultOpenApi: 'unknown_default_open_api',
};
