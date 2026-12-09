import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';

/// Consumer-side recipes for motions the template keeps out of its shared
/// library (docs/motion.md): a flip card and a drawn success check. Copy
/// them into a feature when a product needs one.
class MotionRecipes extends StatelessWidget {
  const MotionRecipes({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Flip card: tap to flip'),
      SizedBox(height: AppSpacing.sm),
      _FlipCard(key: ValueKey('flip-card')),
      SizedBox(height: AppSpacing.lg),
      Text('Success check'),
      SizedBox(height: AppSpacing.sm),
      _SuccessCheck(key: ValueKey('success-check')),
    ],
  );
}

class _FlipCard extends StatefulWidget {
  const _FlipCard({super.key});
  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppDuration.slow,
  );
  late final CurvedAnimation _turn = CurvedAnimation(
    parent: _controller,
    curve: AppCurve.swap,
  );
  bool _back = false;

  @override
  void dispose() {
    _turn.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _flip() {
    setState(() => _back = !_back);
    if (context.reduceMotion) {
      _controller.value = _back ? 1 : 0;
    } else if (_back) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sample = AppLocalizations.of(context).catalogSample;
    return AnimatedBuilder(
      animation: _turn,
      builder: (context, _) {
        final angle = _turn.value * math.pi;
        final showBack = angle > math.pi / 2;
        final face = showBack
            ? Transform(
                alignment: Alignment.center,
                transform: Matrix4.rotationY(math.pi),
                child: const Text('Back'),
              )
            : Text(sample);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001) // perspective
            ..rotateY(angle),
          child: Semantics(
            label: showBack ? 'Card back' : 'Card front',
            hint: 'Flip the card',
            child: AppCard(
              onTap: _flip,
              child: SizedBox(
                height: 140, // token-ok: recipe demo card height
                child: Center(child: face),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SuccessCheck extends StatefulWidget {
  const _SuccessCheck({super.key});
  @override
  State<_SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<_SuccessCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppDuration.moderate,
    value: 1,
  );
  late final CurvedAnimation _draw = CurvedAnimation(
    parent: _controller,
    curve: AppCurve.enter,
  );

  @override
  void dispose() {
    _draw.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _replay() {
    if (context.reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: Semantics(
          label: 'Success',
          image: true,
          child: SizedBox.square(
            dimension: AppIconSize.xxl,
            child: CustomPaint(
              painter: _CheckPainter(_draw, context.appColors.success),
            ),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      AppButton(
        label: AppLocalizations.of(context).catalogAnimate,
        onPressed: _replay,
      ),
    ],
  );
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.2, size.height * 0.55)
      ..lineTo(size.width * 0.42, size.height * 0.75)
      ..lineTo(size.width * 0.8, size.height * 0.3);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(
        metric.extractPath(0, metric.length * progress.value),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.color != color;
}
