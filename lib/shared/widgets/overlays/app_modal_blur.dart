import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';

/// Blurs whatever is painted behind a modal, full-bleed, then paints [child] on
/// top. `BackdropFilter` only blurs within its own paint bounds, so the filter
/// must fill the route — a bare `BackdropFilter(child: Dialog(...))` would blur
/// only the dialog's own box.
class AppModalBlur extends StatelessWidget {
  const AppModalBlur({
    required this.child,
    this.sigma = AppBlur.modal,
    super.key,
  });

  final Widget child;

  /// The blur strength. Defaults to the modal token; the loading overlay
  /// drives this down to 0 for its entrance/exit ramp instead of hard-cutting.
  final double sigma;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: const ColoredBox(color: Colors.transparent),
        ),
      ),
      child,
    ],
  );
}
