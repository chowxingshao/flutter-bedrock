import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/_template/data/datasources/example_remote_data_source.dart';
import 'package:flutter_bedrock/features/_template/domain/entities/example.dart';
import 'package:flutter_bedrock/features/_template/domain/repositories/example_repository.dart';

/// Concrete repository: orchestrates the remote data source (and, in a real
/// feature, the local cache / Drift DB) and maps DTOs to domain entities.
///
/// Note how it consumes a `Result` from the data source and re-maps the
/// success branch while passing failures through unchanged — no try/catch and
/// no exceptions leak upward.
class ExampleRepositoryImpl implements ExampleRepository {
  ExampleRepositoryImpl(this._remote);

  final ExampleRemoteDataSource _remote;

  @override
  FutureResult<List<Example>> getExamples() async {
    final result = await _remote.fetchExamples();
    return result.map((dtos) => dtos.map((d) => d.toEntity()).toList());
  }

  @override
  FutureResult<Example> getExample(int id) async {
    final result = await _remote.fetchExample(id);
    return result.map((dto) => dto.toEntity());
  }
}
