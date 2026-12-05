import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_banner/app_banner.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';
import 'package:intl/intl.dart';

/// "Showing saved data from {time}" above data read from the local database,
/// while it cannot be refreshed: the background fetch failed or the device is
/// offline. Shows nothing for network data or for cached data that refreshed.
/// Shared so generated `--cached` features can use it (docs/generators.md).
class AppSavedDataBanner extends StatelessWidget {
  const AppSavedDataBanner({
    required this.cachedAt,
    required this.revalidateError,
    required this.onRetry,
    super.key,
  });

  final DateTime? cachedAt;
  final AppException? revalidateError;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final at = cachedAt;
    final offline = !OnlineStatusScope.isOnlineOf(context);
    if (at == null || (revalidateError == null && !offline)) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final now = DateTime.now();
    final today =
        at.year == now.year && at.month == now.month && at.day == now.day;
    final time = today
        ? DateFormat.jm(locale).format(at)
        : DateFormat.MMMd(locale).add_jm().format(at);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppBanner(
        message: l.cachedDataNotice(time),
        leading: const AppIcon(AppIcons.history),
        actions: [
          AppButton(
            label: l.actionRetry,
            variant: AppButtonVariant.text,
            fullWidth: false,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
