// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'loading_overlay.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// App-wide loading state, exposed as a simple `bool` (is anything loading?).
///
/// Uses a reference count so overlapping async operations behave correctly:
/// each `show()` must be paired with a `hide()`, and the overlay only
/// disappears once the last one completes. Call from controllers:
///
/// ```dart
/// ref.read(loadingControllerProvider.notifier).show();
/// try { await work(); } finally {
///   ref.read(loadingControllerProvider.notifier).hide();
/// }
/// ```

@ProviderFor(LoadingController)
final loadingControllerProvider = LoadingControllerProvider._();

/// App-wide loading state, exposed as a simple `bool` (is anything loading?).
///
/// Uses a reference count so overlapping async operations behave correctly:
/// each `show()` must be paired with a `hide()`, and the overlay only
/// disappears once the last one completes. Call from controllers:
///
/// ```dart
/// ref.read(loadingControllerProvider.notifier).show();
/// try { await work(); } finally {
///   ref.read(loadingControllerProvider.notifier).hide();
/// }
/// ```
final class LoadingControllerProvider
    extends $NotifierProvider<LoadingController, bool> {
  /// App-wide loading state, exposed as a simple `bool` (is anything loading?).
  ///
  /// Uses a reference count so overlapping async operations behave correctly:
  /// each `show()` must be paired with a `hide()`, and the overlay only
  /// disappears once the last one completes. Call from controllers:
  ///
  /// ```dart
  /// ref.read(loadingControllerProvider.notifier).show();
  /// try { await work(); } finally {
  ///   ref.read(loadingControllerProvider.notifier).hide();
  /// }
  /// ```
  LoadingControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'loadingControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$loadingControllerHash();

  @$internal
  @override
  LoadingController create() => LoadingController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$loadingControllerHash() => r'a7f8b13abecf65b9f6336b9965d570de0c381b3c';

/// App-wide loading state, exposed as a simple `bool` (is anything loading?).
///
/// Uses a reference count so overlapping async operations behave correctly:
/// each `show()` must be paired with a `hide()`, and the overlay only
/// disappears once the last one completes. Call from controllers:
///
/// ```dart
/// ref.read(loadingControllerProvider.notifier).show();
/// try { await work(); } finally {
///   ref.read(loadingControllerProvider.notifier).hide();
/// }
/// ```

abstract class _$LoadingController extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
