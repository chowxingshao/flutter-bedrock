import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_banner/app_banner.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_snack_bar.dart';

final appBannerStory = WidgetStory(
  type: AppBanner,
  family: CatalogSection.feedback,
  note: 'Also shows showAppSnackBar, which has no widget of its own.',
  states: [
    StoryState('Default', (context) {
      final l = AppLocalizations.of(context);
      return AppBanner(
        message: l.catalogSample,
        actions: [
          AppButton(label: l.itemsCancel, fullWidth: false, onPressed: () {}),
        ],
      );
    }),
    StoryState('Snack bar', (context) {
      final l = AppLocalizations.of(context);
      return AppButton(
        label: l.catalogSnackbar,
        onPressed: () => showAppSnackBar(context, message: l.catalogSample),
      );
    }),
  ],
);
