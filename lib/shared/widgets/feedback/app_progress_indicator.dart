import 'package:flutter/material.dart';

enum AppProgressVariant { linear, circular }

class AppProgressIndicator extends StatelessWidget {
  const AppProgressIndicator({
    this.value,
    this.variant = AppProgressVariant.linear,
    this.semanticsLabel,
    super.key,
  });
  final double? value;
  final AppProgressVariant variant;
  final String? semanticsLabel;
  @override
  Widget build(BuildContext context) => switch (variant) {
    AppProgressVariant.linear => LinearProgressIndicator(
      value: value,
      semanticsLabel: semanticsLabel,
    ),
    AppProgressVariant.circular => CircularProgressIndicator(
      value: value,
      semanticsLabel: semanticsLabel,
    ),
  };
}
