// CupertinoPageTransitionsBuilder lives in cupertino.dart; material.dart
// stopped re-exporting it in Flutter 3.44.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

abstract final class AppPageTransitionsTheme {
  static const PageTransitionsTheme build = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
    },
  );
}
