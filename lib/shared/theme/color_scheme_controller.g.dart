// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'color_scheme_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Selects the active theme world ([AppColorScheme]) and persists the choice.
/// `App` threads this into `MaterialApp.theme` — there is no separate
/// light/dark axis; each world already carries its own brightness.
///
/// Defaults to [AppColorScheme.sage] (the template's default look).

@ProviderFor(ColorSchemeController)
final colorSchemeControllerProvider = ColorSchemeControllerProvider._();

/// Selects the active theme world ([AppColorScheme]) and persists the choice.
/// `App` threads this into `MaterialApp.theme` — there is no separate
/// light/dark axis; each world already carries its own brightness.
///
/// Defaults to [AppColorScheme.sage] (the template's default look).
final class ColorSchemeControllerProvider
    extends $NotifierProvider<ColorSchemeController, AppColorScheme> {
  /// Selects the active theme world ([AppColorScheme]) and persists the choice.
  /// `App` threads this into `MaterialApp.theme` — there is no separate
  /// light/dark axis; each world already carries its own brightness.
  ///
  /// Defaults to [AppColorScheme.sage] (the template's default look).
  ColorSchemeControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'colorSchemeControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$colorSchemeControllerHash();

  @$internal
  @override
  ColorSchemeController create() => ColorSchemeController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppColorScheme value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppColorScheme>(value),
    );
  }
}

String _$colorSchemeControllerHash() =>
    r'a9b0cda6fbf0f134d6e9092ca21a6c6d70a72596';

/// Selects the active theme world ([AppColorScheme]) and persists the choice.
/// `App` threads this into `MaterialApp.theme` — there is no separate
/// light/dark axis; each world already carries its own brightness.
///
/// Defaults to [AppColorScheme.sage] (the template's default look).

abstract class _$ColorSchemeController extends $Notifier<AppColorScheme> {
  AppColorScheme build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AppColorScheme, AppColorScheme>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AppColorScheme, AppColorScheme>,
              AppColorScheme,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
