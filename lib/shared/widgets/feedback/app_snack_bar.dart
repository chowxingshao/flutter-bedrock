import 'package:flutter/material.dart';

/// Uses the central SnackBarTheme, without per-screen styling.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showAppSnackBar(
  BuildContext context, {
  required String message,
  SnackBarAction? action,
}) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(message), action: action));
