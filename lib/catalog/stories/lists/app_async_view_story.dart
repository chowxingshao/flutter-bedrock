import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_async_view.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Widget _frame(Widget child, {double height = 240}) => SizedBox(
  height: height, // token-ok: bounded height so the async view can fill it
  child: child,
);

final appAsyncViewStory = WidgetStory(
  type: AppAsyncView,
  family: CatalogSection.lists,
  states: [
    StoryState(
      'Loading',
      (context) => _frame(
        const AppAsyncView<String>(
          value: AsyncLoading<String>(),
          data: Text.new,
        ),
      ),
    ),
    StoryState(
      'Error',
      (context) => _frame(
        AppAsyncView<String>(
          value: const AsyncError<String>(
            NetworkException('offline'),
            StackTrace.empty,
          ),
          data: Text.new,
          onRetry: () {},
        ),
        // AppErrorView does not scroll; it needs more than 240 at large text.
        height: 560,
      ),
    ),
    StoryState(
      'Empty',
      (context) => _frame(
        AppAsyncView<String>(
          value: const AsyncData<String>(''),
          data: Text.new,
          isEmpty: (v) => v.isEmpty,
          emptyBuilder: (context) =>
              AppEmptyState(title: AppLocalizations.of(context).itemsEmpty),
        ),
      ),
    ),
    StoryState(
      'Data',
      (context) => _frame(
        AppAsyncView<String>(
          value: AsyncData<String>(AppLocalizations.of(context).catalogSample),
          data: Text.new,
        ),
      ),
    ),
  ],
);
