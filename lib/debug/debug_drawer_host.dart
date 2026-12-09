import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/debug/debug_drawer.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_floating_action_button/app_floating_action_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The bug button that opens the drawer.
const Key debugDrawerButtonKey = ValueKey('debug-drawer-button');

/// The bug button's side: Material's regular floating action button size.
/// The button is held at exactly this size so its safe-area maths hold
/// whatever the FAB theme says.
const double _buttonSize = 56;

/// The default resting place: the start edge, 70% down the safe height, so
/// it never covers the app's own bottom-end FAB.
const double _defaultFraction = 0.7;

/// Dev/staging only: the bug button on top of every screen (gate screens
/// included) and the drawer it opens. `App` mounts it behind the const
/// `debugToolsAvailable` and only for a non-prod Env (docs/debug-drawer.md).
///
/// It sits above the router's Navigator, so it brings its own Overlay (the
/// button's tooltip and the drawer's routes need one) and its own Navigator
/// (the Logs screen and dialogs open there; the app's router is untouched).
/// Taps anywhere but the button reach the app beneath. While open, the app
/// beneath keeps no focus and is hidden from semantics, and the drawer takes
/// Android back first through a child of the router's back dispatcher, like
/// `AppGate`.
class DebugDrawerHost extends ConsumerStatefulWidget {
  const DebugDrawerHost({
    required this.child,
    required this.backButtonDispatcher,
    super.key,
  });

  /// The app (`AppGate` and the router).
  final Widget child;

  /// The router's back dispatcher (`GoRouter.backButtonDispatcher`).
  final BackButtonDispatcher backButtonDispatcher;

  @override
  ConsumerState<DebugDrawerHost> createState() => _DebugDrawerHostState();
}

class _DebugDrawerHostState extends ConsumerState<DebugDrawerHost> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  /// Created once: `Overlay.initialEntries` is read only on the first
  /// build, so the entry is refreshed with `markNeedsBuild`.
  late final OverlayEntry _layer = OverlayEntry(builder: _buildLayer);

  ChildBackButtonDispatcher? _back;
  ProviderSubscription<bool>? _gate;
  bool _open = false;
  bool _hidden = false;

  /// Resting place: the side, and the button's top within the safe height.
  bool _end = false;
  double _fraction = _defaultFraction;

  /// The button's top-left while it is being dragged.
  Offset? _drag;

  @override
  void initState() {
    super.initState();
    final stored = ref
        .read(keyValueStoreProvider)
        .getString(DebugPrefKeys.buttonPosition);
    final parts = stored?.split(':');
    if (parts != null && parts.length == 2) {
      final fraction = double.tryParse(parts[1]);
      if ((parts[0] == 'start' || parts[0] == 'end') &&
          fraction != null &&
          fraction.isFinite) {
        _end = parts[0] == 'end';
        _fraction = fraction.clamp(0.0, 1.0);
      }
    }
  }

  @override
  void didUpdateWidget(DebugDrawerHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_back != null &&
        oldWidget.backButtonDispatcher != widget.backButtonDispatcher) {
      _releaseBack();
      _claimBack();
    }
  }

  @override
  void dispose() {
    _gate?.close();
    _releaseBack();
    _layer
      ..remove()
      ..dispose();
    super.dispose();
  }

  void _setOpen({required bool open}) {
    if (open == _open || !mounted) return;
    setState(() => _open = open);
    if (open) {
      _claimBack();
      _watchGate();
    } else {
      _gate?.close();
      _gate = null;
      _releaseBack();
    }
    _layer.markNeedsBuild();
  }

  void _hide() {
    _setOpen(open: false);
    _hidden = true;
    _layer.markNeedsBuild();
  }

  /// Taking priority puts this dispatcher last among the router's children,
  /// so it is asked first (`BackButtonDispatcher.invokeCallback`).
  void _claimBack() {
    _back = widget.backButtonDispatcher.createChildBackButtonDispatcher()
      ..addCallback(_onBack)
      ..takePriority();
  }

  /// Removing the last callback makes the parent forget this dispatcher,
  /// so whoever claimed before (`AppGate`, or the router) has back again.
  void _releaseBack() {
    _back?.removeCallback(_onBack);
    _back = null;
  }

  /// `AppGate` claims back when a blocking gate appears, which would put it
  /// ahead of the open drawer: claim again once it has.
  void _watchGate() {
    if (!ref.read(appGatesEnabledProvider)) return;
    _gate = ref.listenManual(
      appGateProvider.select((s) => s.gate.blocking),
      (_, _) => scheduleMicrotask(() => _back?.takePriority()),
    );
  }

  Future<bool> _onBack() async {
    final navigator = _navigatorKey.currentState;
    if (navigator != null && await navigator.maybePop()) return true;
    _setOpen(open: false);
    return true;
  }

  @override
  Widget build(BuildContext context) => Stack(
    // The app keeps the tight constraints MaterialApp's builder gives it.
    fit: StackFit.expand,
    children: [
      ExcludeSemantics(
        excluding: _open,
        child: ExcludeFocus(excluding: _open, child: widget.child),
      ),
      Positioned.fill(
        child: Semantics(
          identifier: debugToolsMarker,
          container: true,
          child: Overlay(initialEntries: [_layer]),
        ),
      ),
    ],
  );

  Widget _buildLayer(BuildContext context) => Stack(
    children: [
      if (_open)
        Positioned.fill(
          child: HeroControllerScope.none(
            child: Navigator(
              key: _navigatorKey,
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => DebugDrawer(
                  onClose: () => _setOpen(open: false),
                  onHideButton: _hide,
                ),
              ),
            ),
          ),
        ),
      if (!_open && !_hidden) _button(context),
    ],
  );

  /// The draggable button. It rests against the start or end edge inside
  /// the safe area; a release snaps it to the nearer edge (a jump, so
  /// reduced motion needs nothing) and stores where it rests.
  Widget _button(BuildContext context) {
    final media = MediaQuery.of(context);
    final left = media.padding.left + AppSpacing.sm;
    final right = math.max(
      left,
      media.size.width - media.padding.right - AppSpacing.sm - _buttonSize,
    );
    final top = media.padding.top + AppSpacing.sm;
    final span = math.max<double>(
      0,
      media.size.height -
          media.padding.bottom -
          AppSpacing.sm -
          _buttonSize -
          top,
    );
    // Start is the left edge in left-to-right text, the right one otherwise.
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final rest = Offset(_end == ltr ? right : left, top + span * _fraction);
    final at = _drag ?? rest;

    return Positioned(
      left: at.dx,
      top: at.dy,
      child: GestureDetector(
        onPanStart: (_) => _drag = at,
        onPanUpdate: (details) {
          _drag = (_drag ?? at) + details.delta;
          _layer.markNeedsBuild();
        },
        onPanEnd: (_) => _drop(media, ltr: ltr, top: top, span: span),
        onPanCancel: () {
          _drag = null;
          _layer.markNeedsBuild();
        },
        child: SizedBox.square(
          dimension: _buttonSize,
          child: AppFloatingActionButton(
            key: debugDrawerButtonKey,
            tooltip: 'Debug tools',
            onPressed: () => _setOpen(open: true),
            child: const AppIcon(AppIcons.debug),
          ),
        ),
      ),
    );
  }

  void _drop(
    MediaQueryData media, {
    required bool ltr,
    required double top,
    required double span,
  }) {
    final at = _drag;
    _drag = null;
    if (at == null) return;
    final onRight = at.dx + _buttonSize / 2 > media.size.width / 2;
    _end = onRight == ltr;
    if (span > 0) _fraction = ((at.dy - top) / span).clamp(0.0, 1.0);
    unawaited(
      ref
          .read(keyValueStoreProvider)
          .setString(
            DebugPrefKeys.buttonPosition,
            '${_end ? 'end' : 'start'}:${_fraction.toStringAsFixed(3)}',
          ),
    );
    _layer.markNeedsBuild();
  }
}
