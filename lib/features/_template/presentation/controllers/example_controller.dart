import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/features/_template/data/datasources/example_remote_data_source.dart';
import 'package:flutter_bedrock/features/_template/data/repositories/example_repository_impl.dart';
import 'package:flutter_bedrock/features/_template/domain/entities/example.dart';
import 'package:flutter_bedrock/features/_template/domain/repositories/example_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'example_controller.g.dart';

/// Wires the repository for this feature. In a larger feature you might
/// register the repo in GetIt instead; for a self-contained slice, composing
/// it from [baseApiProvider] here is simplest and fully testable via overrides.
final exampleRepositoryProvider = Provider<ExampleRepository>((ref) {
  final api = ref.watch(baseApiProvider);
  return ExampleRepositoryImpl(ExampleRemoteDataSource(api));
});

/// An async controller (Riverpod code-gen). The `build` method loads the
/// initial state; the UI renders the resulting [AsyncValue]
/// (loading/data/error) directly. A [Result.failure] is rethrown so it surfaces
/// as `AsyncError`, which the widget layer renders with `AppErrorView`.
@riverpod
class ExampleController extends _$ExampleController {
  @override
  Future<List<Example>> build() => _load();

  /// Re-fetches, flipping the UI to a loading state first.
  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_load);
  }

  Future<List<Example>> _load() async {
    final result = await ref.read(exampleRepositoryProvider).getExamples();
    return result.when(
      success: (examples) => examples,
      failure: (error) => throw error,
    );
  }
}
