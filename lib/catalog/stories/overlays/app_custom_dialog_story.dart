import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_bottom_sheet.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_custom_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog.dart';

final appCustomDialogStory = WidgetStory(
  type: AppCustomDialog,
  family: CatalogSection.overlays,
  covers: const [AppDialogLayout],
  note: 'Also opens showAppBottomSheet, which has no widget of its own.',
  states: [
    StoryState('Inline', (context) {
      final l = AppLocalizations.of(context);
      return AppCustomDialog(
        title: l.catalogSample,
        content: Text(l.itemsDescription),
        confirmLabel: l.itemsCancel,
        onConfirm: () {},
      );
    }),
    StoryState('Opened', (context) {
      final l = AppLocalizations.of(context);
      return AppButton(
        label: l.catalogDialog,
        onPressed: () => showAppCustomDialog<void>(
          context,
          builder: (context) => AppCustomDialog(
            title: l.catalogSample,
            content: Text(l.itemsDescription),
            confirmLabel: l.itemsCancel,
            onConfirm: () => Navigator.pop(context),
          ),
        ),
      );
    }),
    StoryState('Bottom sheet', (context) {
      final l = AppLocalizations.of(context);
      return AppButton(
        label: l.catalogSheet,
        onPressed: () => showAppBottomSheet<void>(
          context,
          title: l.catalogSample,
          builder: (context, controller) => Text(l.itemsDescription),
        ),
      );
    }),
  ],
);
