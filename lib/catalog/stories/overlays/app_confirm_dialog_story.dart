import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';

final appConfirmDialogStory = WidgetStory(
  type: AppConfirmDialog,
  family: CatalogSection.overlays,
  note: 'Usually opened with showAppConfirmDialog.',
  states: [
    StoryState('Default', (context) {
      final l = AppLocalizations.of(context);
      return AppConfirmDialog(
        title: l.catalogSample,
        message: l.itemsDescription,
      );
    }),
    StoryState('Destructive', (context) {
      final l = AppLocalizations.of(context);
      return AppConfirmDialog(
        title: l.catalogSample,
        message: l.itemsDescription,
        destructive: true,
      );
    }, golden: true),
    StoryState('Opened', (context) {
      final l = AppLocalizations.of(context);
      return AppButton(
        label: l.catalogDialog,
        onPressed: () => showAppConfirmDialog(
          context,
          title: l.catalogSample,
          message: l.itemsDescription,
        ),
      );
    }),
  ],
);
