import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';

final appTextFieldStory = WidgetStory(
  type: AppTextField,
  family: CatalogSection.inputs,
  states: [
    StoryState(
      'Default',
      (context) => AppTextField(
        label: AppLocalizations.of(context).itemsName,
        isRequired: true,
      ),
    ),
    StoryState(
      'Password',
      (context) => AppTextField(
        obscureText: true,
        label: AppLocalizations.of(context).loginPassword,
      ),
    ),
    StoryState(
      'Number',
      (context) => AppTextField(
        keyboardType: TextInputType.number,
        label: AppLocalizations.of(context).catalogSample,
      ),
    ),
    StoryState('Error', (context) {
      final l = AppLocalizations.of(context);
      return AppTextField(label: l.itemsName, errorText: l.itemsNameInvalid);
    }),
    StoryState(
      'Disabled',
      (context) => AppTextField(
        enabled: false,
        label: AppLocalizations.of(context).itemsName,
      ),
    ),
  ],
);
