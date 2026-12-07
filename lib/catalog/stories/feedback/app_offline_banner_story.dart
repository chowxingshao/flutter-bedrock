import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_offline_banner.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';

final appOfflineBannerStory = WidgetStory(
  type: AppOfflineBanner,
  family: CatalogSection.feedback,
  covers: const [OnlineStatusScope],
  states: [
    StoryState(
      'Offline',
      (context) => const OnlineStatusScope(
        isOnline: false,
        child: AppOfflineBanner(),
      ),
    ),
  ],
);
