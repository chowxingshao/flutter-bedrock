// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'locale_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Holds the user's selected locale and persists it across launches.
///
/// A `null` state means "follow the device locale". The selection is stored in
/// [KeyValueStore] so it survives restarts. Wired into `MaterialApp.router`'s
/// `locale` parameter by the app shell.

@ProviderFor(LocaleController)
final localeControllerProvider = LocaleControllerProvider._();

/// Holds the user's selected locale and persists it across launches.
///
/// A `null` state means "follow the device locale". The selection is stored in
/// [KeyValueStore] so it survives restarts. Wired into `MaterialApp.router`'s
/// `locale` parameter by the app shell.
final class LocaleControllerProvider
    extends $NotifierProvider<LocaleController, Locale?> {
  /// Holds the user's selected locale and persists it across launches.
  ///
  /// A `null` state means "follow the device locale". The selection is stored in
  /// [KeyValueStore] so it survives restarts. Wired into `MaterialApp.router`'s
  /// `locale` parameter by the app shell.
  LocaleControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localeControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localeControllerHash();

  @$internal
  @override
  LocaleController create() => LocaleController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Locale? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Locale?>(value),
    );
  }
}

String _$localeControllerHash() => r'6e702c1294878f24221dbbfdeabe2d0a4890f57a';

/// Holds the user's selected locale and persists it across launches.
///
/// A `null` state means "follow the device locale". The selection is stored in
/// [KeyValueStore] so it survives restarts. Wired into `MaterialApp.router`'s
/// `locale` parameter by the app shell.

abstract class _$LocaleController extends $Notifier<Locale?> {
  Locale? build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<Locale?, Locale?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Locale?, Locale?>,
              Locale?,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
