import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_saved_data_banner.dart';

final appSavedDataBannerStory = WidgetStory(
  type: AppSavedDataBanner,
  family: CatalogSection.feedback,
  states: [
    StoryState(
      'Refresh failed',
      (context) => AppSavedDataBanner(
        cachedAt: DateTime.now().subtract(const Duration(hours: 2)),
        revalidateError: const NetworkException('offline'),
        onRetry: () {},
      ),
    ),
  ],
);
