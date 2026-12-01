import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_reveal/app_reveal.dart';
import 'package:motor/motor.dart';

/// Consumer-side example of building motion, rather than a prescribed counter widget.
class MotionExample extends StatefulWidget {
  const MotionExample({super.key});
  @override
  State<MotionExample> createState() => _MotionExampleState();
}

class _MotionExampleState extends State<MotionExample> {
  bool _expanded = false;
  int _reveal = 0;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.catalogMotionHelp),
        const SizedBox(height: AppSpacing.md),
        if (context.reduceMotion)
          _sample(context, _expanded ? 160 : 40)
        else
          SingleMotionBuilder(
            motion: AppMotion.resolve(context, AppMotion.press),
            value: _expanded ? 160 : 40,
            builder: (context, value, child) => _sample(context, value),
          ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: l.catalogAnimate,
          onPressed: () => setState(() {
            _expanded = !_expanded;
            _reveal++;
          }),
        ),
        const SizedBox(height: AppSpacing.md),
        AppReveal(key: ValueKey(_reveal), child: Text(l.catalogSample)),
      ],
    );
  }

  Widget _sample(BuildContext context, double width) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Container(
      key: const ValueKey('motion-sample'),
      width: width,
      height: 40,
      color: context.appColors.primary,
    ),
  );
}
