import 'package:flutter_bedrock/core/network/api_endpoints.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/_template/data/models/example_dto.dart';

/// Talks to the backend for this feature, using [BaseApi] (never raw Dio).
/// Returns DTOs wrapped in [Result]; the repository decides on caching and
/// maps DTOs to domain entities.
class ExampleRemoteDataSource {
  ExampleRemoteDataSource(this._api);

  final BaseApi _api;

  FutureResult<List<ExampleDto>> fetchExamples() {
    return _api.get<List<ExampleDto>>(
      ApiEndpoints.examples,
      parser: (json) {
        final list = json['data'] as List<dynamic>? ?? <dynamic>[];
        return list
            .map((e) => ExampleDto.fromJson(e as Json))
            .toList(growable: false);
      },
    );
  }

  FutureResult<ExampleDto> fetchExample(int id) {
    return _api.get<ExampleDto>(
      '${ApiEndpoints.examples}/$id',
      parser: ExampleDto.fromJson,
    );
  }
}
