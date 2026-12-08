import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';

/// The Flutter fallback privacy screen (docs/security.md#privacy-screen): in
/// [PrivacyScreenMode.overlay] it covers [child] with the surface colour
/// while the app is inactive, hidden or paused. In any other mode it returns
/// [child] and listens to nothing. The covered app stays mounted.
///
/// Best effort: Android may take its Recents snapshot before this frame is
/// drawn. Android 13+ and iOS use native protection instead.
class PrivacyOverlay extends StatefulWidget {
  const PrivacyOverlay({required this.mode, required this.child, super.key});

  static const coverKey = ValueKey<String>('privacy-cover');

  final PrivacyScreenMode mode;
  final Widget child;

  @override
  State<PrivacyOverlay> createState() => _PrivacyOverlayState();
}

class _PrivacyOverlayState extends State<PrivacyOverlay> {
  AppLifecycleListener? _listener;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PrivacyOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) _sync();
  }

  void _sync() {
    if (widget.mode == PrivacyScreenMode.overlay) {
      _listener ??= AppLifecycleListener(onStateChange: _onStateChange);
    } else {
      _listener?.dispose();
      _listener = null;
      _covered = false;
    }
  }

  void _onStateChange(AppLifecycleState state) {
    final covered = switch (state) {
      AppLifecycleState.inactive ||
      AppLifecycleState.hidden ||
      AppLifecycleState.paused => true,
      AppLifecycleState.resumed => false,
      AppLifecycleState.detached => _covered,
    };
    if (covered != _covered) setState(() => _covered = covered);
  }

  @override
  void dispose() {
    _listener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mode != PrivacyScreenMode.overlay) return widget.child;
    return Stack(
      alignment: Alignment.topLeft,
      children: [
        widget.child,
        if (_covered)
          Positioned.fill(
            key: PrivacyOverlay.coverKey,
            child: ExcludeSemantics(
              child: ColoredBox(color: Theme.of(context).colorScheme.surface),
            ),
          ),
      ],
    );
  }
}
