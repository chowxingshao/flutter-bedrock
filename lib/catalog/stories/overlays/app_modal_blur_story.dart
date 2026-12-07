import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_chip/app_chip.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_modal_blur.dart';

final appModalBlurStory = WidgetStory(
  type: AppModalBlur,
  family: CatalogSection.overlays,
  states: [
    StoryState(
      'Default',
      (context) => SizedBox(
        // token-ok: fixed frame so the blur has something to cover
        height: 160,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final tone in AppTone.values)
                  AppChip(label: tone.name, tone: tone),
              ],
            ),
            AppModalBlur(
              child: Center(
                child: Text(AppLocalizations.of(context).catalogSample),
              ),
            ),
          ],
        ),
      ),
    ),
  ],
);
