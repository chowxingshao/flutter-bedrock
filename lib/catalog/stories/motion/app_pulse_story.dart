import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_pulse.dart';

Widget _pulseDemo({required int? repeats}) {
  var active = false;
  return StatefulBuilder(
    builder: (context, setState) {
      final l = AppLocalizations.of(context);
      return storyColumn([
        AppButton(
          label: l.catalogAnimate,
          onPressed: () => setState(() => active = !active),
        ),
        Center(
          child: AppPulse(
            active: active,
            repeats: repeats,
            child: Text(l.catalogSample),
          ),
        ),
      ]);
    },
  );
}

final appPulseStory = WidgetStory(
  type: AppPulse,
  family: CatalogSection.motion,
  note: 'Pulses while active; the button toggles active.',
  states: [
    StoryState('Three beats', (_) => _pulseDemo(repeats: 3)),
    StoryState('Until stopped', (_) => _pulseDemo(repeats: null)),
  ],
);
