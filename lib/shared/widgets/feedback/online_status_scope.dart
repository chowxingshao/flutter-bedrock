import 'package:flutter/widgets.dart';

/// Carries the app's online flag to shared widgets (the offline banner)
/// without them needing a registered `ConnectivityService`.
///
/// `app.dart` provides it from `onlineStatusProvider`. Without a scope
/// (widget tests, the catalog) [isOnlineOf] reports online.
class OnlineStatusScope extends InheritedWidget {
  const OnlineStatusScope({
    required this.isOnline,
    required super.child,
    super.key,
  });

  final bool isOnline;

  static bool isOnlineOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<OnlineStatusScope>()
          ?.isOnline ??
      true;

  @override
  bool updateShouldNotify(OnlineStatusScope oldWidget) =>
      oldWidget.isOnline != isOnline;
}
