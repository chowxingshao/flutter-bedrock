// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'example_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// An async controller (Riverpod code-gen). The `build` method loads the
/// initial state; the UI renders the resulting [AsyncValue]
/// (loading/data/error) directly. A [Result.failure] is rethrown so it surfaces
/// as `AsyncError`, which the widget layer renders with `AppErrorView`.

@ProviderFor(ExampleController)
final exampleControllerProvider = ExampleControllerProvider._();

/// An async controller (Riverpod code-gen). The `build` method loads the
/// initial state; the UI renders the resulting [AsyncValue]
/// (loading/data/error) directly. A [Result.failure] is rethrown so it surfaces
/// as `AsyncError`, which the widget layer renders with `AppErrorView`.
final class ExampleControllerProvider
    extends $AsyncNotifierProvider<ExampleController, List<Example>> {
  /// An async controller (Riverpod code-gen). The `build` method loads the
  /// initial state; the UI renders the resulting [AsyncValue]
  /// (loading/data/error) directly. A [Result.failure] is rethrown so it surfaces
  /// as `AsyncError`, which the widget layer renders with `AppErrorView`.
  ExampleControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'exampleControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$exampleControllerHash();

  @$internal
  @override
  ExampleController create() => ExampleController();
}

String _$exampleControllerHash() => r'e27aefb076eff16b76310c442f148bbb931a0bc8';

/// An async controller (Riverpod code-gen). The `build` method loads the
/// initial state; the UI renders the resulting [AsyncValue]
/// (loading/data/error) directly. A [Result.failure] is rethrown so it surfaces
/// as `AsyncError`, which the widget layer renders with `AppErrorView`.

abstract class _$ExampleController extends $AsyncNotifier<List<Example>> {
  FutureOr<List<Example>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<Example>>, List<Example>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<Example>>, List<Example>>,
              AsyncValue<List<Example>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
