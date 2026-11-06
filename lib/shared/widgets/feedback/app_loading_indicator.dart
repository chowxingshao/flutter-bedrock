import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_progress_indicator.dart';

/// The app's standard page-level loading state: a centred [CircularProgressIndicator].
/// Use it anywhere a "we're loading" placeholder goes (a page's first load,
/// the global [LoadingOverlay]).
///
/// For tiny inline spinners (inside a button, an avatar upload badge, a
/// load-more footer) use a bare [CircularProgressIndicator] instead — this is
/// only for the page-level state.
class AppLoadingIndicator extends StatelessWidget {
  const AppLoadingIndicator({this.size = 48, super.key});

  /// The diameter the ring is constrained to.
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: const AppProgressIndicator(variant: AppProgressVariant.circular),
      ),
    );
  }
}
