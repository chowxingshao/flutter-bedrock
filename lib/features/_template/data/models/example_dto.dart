import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/_template/domain/entities/example.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'example_dto.freezed.dart';
part 'example_dto.g.dart';

/// Data Transfer Object — the wire shape returned by the backend. Generated
/// with Freezed (immutability, equality, copyWith) + json_serializable
/// (fromJson/toJson). DTOs stay in the data layer; map them to a domain
/// [Example] before handing data upward.
@freezed
abstract class ExampleDto with _$ExampleDto {
  const ExampleDto._();

  const factory ExampleDto({
    required int id,
    required String name,
  }) = _ExampleDto;

  factory ExampleDto.fromJson(Json json) => _$ExampleDtoFromJson(json);

  /// Maps this DTO into the domain entity used by the rest of the app.
  Example toEntity() => Example(id: id, name: name);
}
