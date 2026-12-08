import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/domain/gate_state.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/force_update_screen.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/maintenance_screen.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/store_launcher.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/widgets/update_prompt.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sits above the router (in `MaterialApp.router`'s builder). Force update
/// and maintenance paint a screen over the router, which stays mounted but
/// offstage so its pages and any pending navigation survive; Android back
/// then exits the app instead of popping the hidden pages (claimed after the
/// first frame, once the router has registered its own back callback), and
/// the hidden router cannot hold focus. Update available shows a one-time
/// prompt on the router's navigator; a blocking state removes it. Off
/// (`ENABLE_APP_GATES=false`): returns [child] and reads nothing.
class AppGate extends ConsumerStatefulWidget {
  const AppGate({
    required this.child,
    required this.navigatorKey,
    required this.backButtonDispatcher,
    this.onResetDemo,
    super.key,
  });

  final Widget child;

  /// The router's root navigator (`GoRouter.routerDelegate.navigatorKey`).
  final GlobalKey<NavigatorState> navigatorKey;

  /// The router's back dispatcher (`GoRouter.backButtonDispatcher`).
  final BackButtonDispatcher backButtonDispatcher;

  /// Mock backend only: sets the demo scenario back to normal.
  final VoidCallback? onResetDemo;

  @override
  ConsumerState<AppGate> createState() => _AppGateState();
}

class _AppGateState extends ConsumerState<AppGate> {
  late final bool _enabled;
  ChildBackButtonDispatcher? _back;

  /// Whether the first frame is done. Until then the router has not
  /// registered its own back callback, and a child dispatcher cannot take
  /// priority over it.
  bool _routerReady = false;
  bool _promptShown = false;
  bool _promptScheduled = false;
  Route<bool>? _prompt;

  @override
  void initState() {
    super.initState();
    _enabled = ref.read(appGatesEnabledProvider);
    if (_enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _routerReady = true;
        if (mounted && ref.read(appGateProvider).gate.blocking) _claimBack();
      });
      ref.listenManual(
        appGateProvider.select((s) => s.gate),
        (_, gate) => _onGate(gate),
        fireImmediately: true,
      );
    }
  }

  @override
  void dispose() {
    _releaseBack();
    super.dispose();
  }

  void _onGate(GateState gate) {
    if (gate.blocking) {
      // Before the first frame, the post-frame callback claims it.
      if (_routerReady) _claimBack();
      _closePrompt();
      return;
    }
    _releaseBack();
    if (gate is GateUpdateAvailable && !_promptShown && !_promptScheduled) {
      _promptScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _promptScheduled = false;
        unawaited(_showPrompt());
      });
    }
  }

  Future<void> _showPrompt() async {
    // The gate may have changed since this was scheduled.
    if (!mounted || _promptShown) return;
    final gate = ref.read(appGateProvider).gate;
    if (gate is! GateUpdateAvailable) return;
    final navigator = widget.navigatorKey.currentState;
    final overlayContext = navigator?.overlay?.context;
    if (navigator == null || overlayContext == null) return;
    _promptShown = true;
    final route = updatePromptRoute(
      overlayContext,
      hasStore: gate.storeUrl != null,
    );
    _prompt = route;
    final update = await navigator.push(route) ?? false;
    if (identical(_prompt, route)) _prompt = null;
    if (!mounted) return;
    final url = gate.storeUrl;
    if (update && url != null) {
      await ref.read(storeLauncherProvider)(url);
    } else if (ref.read(appGateProvider).gate is GateUpdateAvailable) {
      await ref.read(appGateProvider.notifier).dismissUpdate();
    }
  }

  /// Removes the prompt's own route at once (no exit animation, which would
  /// not run under the paused, offstage router), leaving any page above it.
  void _closePrompt() {
    final route = _prompt;
    _prompt = null;
    if (route == null || !route.isActive) return;
    route.navigator?.removeRoute(route);
  }

  void _claimBack() {
    if (_back != null) return;
    _back = widget.backButtonDispatcher.createChildBackButtonDispatcher()
      ..addCallback(_exit)
      ..takePriority();
  }

  void _releaseBack() {
    _back?.removeCallback(_exit);
    _back = null;
  }

  Future<bool> _exit() async {
    await SystemNavigator.pop();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return widget.child;
    final gate = ref.watch(appGateProvider.select((s) => s.gate));
    final screen = switch (gate) {
      GateForceUpdate(:final storeUrl) => ForceUpdateScreen(
        storeUrl: storeUrl,
        onResetDemo: widget.onResetDemo,
      ),
      GateMaintenance() => MaintenanceScreen(onResetDemo: widget.onResetDemo),
      _ => null,
    };
    return Stack(
      fit: StackFit.expand,
      children: [
        // Always first, so the router keeps its element (and state) when a
        // gate screen comes and goes.
        Offstage(
          offstage: screen != null,
          child: TickerMode(
            enabled: screen == null,
            // The hidden router keeps no focus and cannot take it.
            child: ExcludeFocus(excluding: screen != null, child: widget.child),
          ),
        ),
        if (screen != null)
          // Its own navigator gives the screen an Overlay (dialogs, ink).
          Navigator(
            pages: [
              MaterialPage<void>(
                key: ValueKey(gate.runtimeType),
                child: screen,
              ),
            ],
            onDidRemovePage: (_) {},
          ),
      ],
    );
  }
}
