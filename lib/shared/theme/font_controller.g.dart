// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'font_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Selects the active app font and persists the choice. Independent of
/// light/dark and the accent family; `App` threads this into both
/// `MaterialApp.theme` and `darkTheme`.
///
/// Defaults to [AppFontFamily.montserrat] — the app's currently shipped font
/// (`kAppFontFamily`) — so an untouched preference changes nothing.

@ProviderFor(FontController)
final fontControllerProvider = FontControllerProvider._();

/// Selects the active app font and persists the choice. Independent of
/// light/dark and the accent family; `App` threads this into both
/// `MaterialApp.theme` and `darkTheme`.
///
/// Defaults to [AppFontFamily.montserrat] — the app's currently shipped font
/// (`kAppFontFamily`) — so an untouched preference changes nothing.
final class FontControllerProvider
    extends $NotifierProvider<FontController, AppFontFamily> {
  /// Selects the active app font and persists the choice. Independent of
  /// light/dark and the accent family; `App` threads this into both
  /// `MaterialApp.theme` and `darkTheme`.
  ///
  /// Defaults to [AppFontFamily.montserrat] — the app's currently shipped font
  /// (`kAppFontFamily`) — so an untouched preference changes nothing.
  FontControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'fontControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$fontControllerHash();

  @$internal
  @override
  FontController create() => FontController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppFontFamily value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppFontFamily>(value),
    );
  }
}

String _$fontControllerHash() => r'a69eb5c3f1a4ebd268b11b05dcaf4c88ec41ba5a';

/// Selects the active app font and persists the choice. Independent of
/// light/dark and the accent family; `App` threads this into both
/// `MaterialApp.theme` and `darkTheme`.
///
/// Defaults to [AppFontFamily.montserrat] — the app's currently shipped font
/// (`kAppFontFamily`) — so an untouched preference changes nothing.

abstract class _$FontController extends $Notifier<AppFontFamily> {
  AppFontFamily build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AppFontFamily, AppFontFamily>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AppFontFamily, AppFontFamily>,
              AppFontFamily,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
