import 'package:flutter/material.dart';

class AppDivider extends StatelessWidget {
  const AppDivider({this.indent, this.endIndent, this.height, super.key});
  final double? indent;
  final double? endIndent;
  final double? height;
  @override
  Widget build(BuildContext context) =>
      Divider(indent: indent, endIndent: endIndent, height: height);
}
