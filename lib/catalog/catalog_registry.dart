import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';

enum CatalogSection {
  actions,
  inputs,
  selection,
  surfaces,
  navigation,
  overlays,
  feedback,
  lists,
  motion,
  api,
}

/// The localized title of [section].
String catalogSectionTitle(AppLocalizations l, CatalogSection section) =>
    switch (section) {
      CatalogSection.actions => l.catalogActions,
      CatalogSection.inputs => l.catalogInputs,
      CatalogSection.selection => l.catalogSelection,
      CatalogSection.surfaces => l.catalogSurfaces,
      CatalogSection.navigation => l.catalogNavigation,
      CatalogSection.overlays => l.catalogOverlays,
      CatalogSection.feedback => l.catalogFeedback,
      CatalogSection.lists => l.catalogLists,
      CatalogSection.motion => l.catalogMotion,
      CatalogSection.api => l.catalogApi,
    };
