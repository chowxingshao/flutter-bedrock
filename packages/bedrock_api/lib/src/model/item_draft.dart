//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

part 'item_draft.g.dart';

@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class ItemDraft {
  /// Returns a new [ItemDraft] instance.
  ItemDraft({required this.name, this.description = '', this.status});

  @JsonKey(name: r'name', required: true, includeIfNull: false)
  final String name;

  @JsonKey(
    defaultValue: '',
    name: r'description',
    required: false,
    includeIfNull: false,
  )
  final String? description;

  @JsonKey(
    name: r'status',
    required: false,
    includeIfNull: false,
    unknownEnumValue: ItemDraftStatusEnum.unknownDefaultOpenApi,
  )
  final ItemDraftStatusEnum? status;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemDraft &&
          other.name == name &&
          other.description == description &&
          other.status == status;

  @override
  int get hashCode => name.hashCode + description.hashCode + status.hashCode;

  factory ItemDraft.fromJson(Map<String, dynamic> json) =>
      _$ItemDraftFromJson(json);

  Map<String, dynamic> toJson() => _$ItemDraftToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }
}

enum ItemDraftStatusEnum {
  @JsonValue(r'active')
  active(r'active'),
  @JsonValue(r'archived')
  archived(r'archived'),
  @JsonValue(r'unknown_default_open_api')
  unknownDefaultOpenApi(r'unknown_default_open_api');

  const ItemDraftStatusEnum(this.value);

  final String value;

  @override
  String toString() => value;
}
