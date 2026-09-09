// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tab_reentry.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// A per-branch "re-entry" tick that [MainShell] bumps ([entered]) each time a
/// bottom-nav tab is selected. A tab's root screen `ref.listen`s its own branch
/// index and refreshes its data whenever the tick changes.
///
/// This is needed because the shell keeps every tab alive in an indexed stack
/// ([StatefulShellRoute.indexedStack]), so a tab never rebuilds on its own when
/// you navigate back to it — meaning changes made on another tab (or a pushed
/// screen) wouldn't otherwise show. It's cheaper than invalidating everything
/// everywhere: the tick only fires on an actual tab tap, and each screen
/// refreshes only the providers it owns.
///
/// ```dart
/// // In a tab's root screen:
/// ref.listen(tabReentryProvider(ShellBranch.home), (_, _) {
///   ref..invalidate(fooProvider)..invalidate(barProvider);
/// });
/// ```

@ProviderFor(TabReentry)
final tabReentryProvider = TabReentryFamily._();

/// A per-branch "re-entry" tick that [MainShell] bumps ([entered]) each time a
/// bottom-nav tab is selected. A tab's root screen `ref.listen`s its own branch
/// index and refreshes its data whenever the tick changes.
///
/// This is needed because the shell keeps every tab alive in an indexed stack
/// ([StatefulShellRoute.indexedStack]), so a tab never rebuilds on its own when
/// you navigate back to it — meaning changes made on another tab (or a pushed
/// screen) wouldn't otherwise show. It's cheaper than invalidating everything
/// everywhere: the tick only fires on an actual tab tap, and each screen
/// refreshes only the providers it owns.
///
/// ```dart
/// // In a tab's root screen:
/// ref.listen(tabReentryProvider(ShellBranch.home), (_, _) {
///   ref..invalidate(fooProvider)..invalidate(barProvider);
/// });
/// ```
final class TabReentryProvider extends $NotifierProvider<TabReentry, int> {
  /// A per-branch "re-entry" tick that [MainShell] bumps ([entered]) each time a
  /// bottom-nav tab is selected. A tab's root screen `ref.listen`s its own branch
  /// index and refreshes its data whenever the tick changes.
  ///
  /// This is needed because the shell keeps every tab alive in an indexed stack
  /// ([StatefulShellRoute.indexedStack]), so a tab never rebuilds on its own when
  /// you navigate back to it — meaning changes made on another tab (or a pushed
  /// screen) wouldn't otherwise show. It's cheaper than invalidating everything
  /// everywhere: the tick only fires on an actual tab tap, and each screen
  /// refreshes only the providers it owns.
  ///
  /// ```dart
  /// // In a tab's root screen:
  /// ref.listen(tabReentryProvider(ShellBranch.home), (_, _) {
  ///   ref..invalidate(fooProvider)..invalidate(barProvider);
  /// });
  /// ```
  TabReentryProvider._({
    required TabReentryFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'tabReentryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$tabReentryHash();

  @override
  String toString() {
    return r'tabReentryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  TabReentry create() => TabReentry();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is TabReentryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$tabReentryHash() => r'64e955b4f1f17fb76e53148530df24452a26cbb0';

/// A per-branch "re-entry" tick that [MainShell] bumps ([entered]) each time a
/// bottom-nav tab is selected. A tab's root screen `ref.listen`s its own branch
/// index and refreshes its data whenever the tick changes.
///
/// This is needed because the shell keeps every tab alive in an indexed stack
/// ([StatefulShellRoute.indexedStack]), so a tab never rebuilds on its own when
/// you navigate back to it — meaning changes made on another tab (or a pushed
/// screen) wouldn't otherwise show. It's cheaper than invalidating everything
/// everywhere: the tick only fires on an actual tab tap, and each screen
/// refreshes only the providers it owns.
///
/// ```dart
/// // In a tab's root screen:
/// ref.listen(tabReentryProvider(ShellBranch.home), (_, _) {
///   ref..invalidate(fooProvider)..invalidate(barProvider);
/// });
/// ```

final class TabReentryFamily extends $Family
    with $ClassFamilyOverride<TabReentry, int, int, int, int> {
  TabReentryFamily._()
    : super(
        retry: null,
        name: r'tabReentryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// A per-branch "re-entry" tick that [MainShell] bumps ([entered]) each time a
  /// bottom-nav tab is selected. A tab's root screen `ref.listen`s its own branch
  /// index and refreshes its data whenever the tick changes.
  ///
  /// This is needed because the shell keeps every tab alive in an indexed stack
  /// ([StatefulShellRoute.indexedStack]), so a tab never rebuilds on its own when
  /// you navigate back to it — meaning changes made on another tab (or a pushed
  /// screen) wouldn't otherwise show. It's cheaper than invalidating everything
  /// everywhere: the tick only fires on an actual tab tap, and each screen
  /// refreshes only the providers it owns.
  ///
  /// ```dart
  /// // In a tab's root screen:
  /// ref.listen(tabReentryProvider(ShellBranch.home), (_, _) {
  ///   ref..invalidate(fooProvider)..invalidate(barProvider);
  /// });
  /// ```

  TabReentryProvider call(int branch) =>
      TabReentryProvider._(argument: branch, from: this);

  @override
  String toString() => r'tabReentryProvider';
}

/// A per-branch "re-entry" tick that [MainShell] bumps ([entered]) each time a
/// bottom-nav tab is selected. A tab's root screen `ref.listen`s its own branch
/// index and refreshes its data whenever the tick changes.
///
/// This is needed because the shell keeps every tab alive in an indexed stack
/// ([StatefulShellRoute.indexedStack]), so a tab never rebuilds on its own when
/// you navigate back to it — meaning changes made on another tab (or a pushed
/// screen) wouldn't otherwise show. It's cheaper than invalidating everything
/// everywhere: the tick only fires on an actual tab tap, and each screen
/// refreshes only the providers it owns.
///
/// ```dart
/// // In a tab's root screen:
/// ref.listen(tabReentryProvider(ShellBranch.home), (_, _) {
///   ref..invalidate(fooProvider)..invalidate(barProvider);
/// });
/// ```

abstract class _$TabReentry extends $Notifier<int> {
  late final _$args = ref.$arg as int;
  int get branch => _$args;

  int build(int branch);
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    element.handleCreate(ref, () => build(_$args));
  }
}
