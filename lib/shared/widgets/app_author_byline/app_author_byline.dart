import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/utils/relative_time.dart';
import 'package:flutter_bedrock/shared/widgets/app_avatar/app_avatar.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// The three shapes an [AppAuthorByline] can take.
enum AppBylineLayout {
  /// Name over the timestamp — e.g. atop a detail screen.
  stacked,

  /// A single line, `Name · time` — e.g. in the footer of a card.
  inline,

  /// Name (+ optional department) in the middle, timestamp trailing — e.g. a
  /// detail-screen byline with a department line (announcement, handbook).
  trailingMeta,
}

/// An author byline: a circular [AppAvatar] beside the author's [name] and a
/// [timestamp], in one of three [layout]s (see [AppBylineLayout]).
///
/// [relative] picks the timestamp format: a compact "3d ago" ([relativeTimeAgo])
/// when true, or an absolute date-time when false.
class AppAuthorByline extends StatelessWidget {
  const AppAuthorByline({
    required this.name,
    required this.timestamp,
    this.imageUrl,
    this.department,
    this.relative = false,
    this.layout = AppBylineLayout.stacked,
    this.size = AppSize.small,
    super.key,
  });

  final String name;
  final DateTime timestamp;
  final String? imageUrl;

  /// Shown under the name in [AppBylineLayout.trailingMeta] only; ignored by
  /// the other layouts.
  final String? department;

  /// When true the timestamp reads as "3d ago"; otherwise an absolute date-time.
  final bool relative;

  /// Which of the three shapes to render. Defaults to [AppBylineLayout.stacked].
  final AppBylineLayout layout;

  /// The avatar size.
  final AppSize size;

  @override
  Widget build(BuildContext context) {
    final text = context.appText;
    final colors = context.appColors;
    final meta = relative
        ? relativeTimeAgo(context.l10n, timestamp)
        : DateFormat.yMMMMd().add_jm().format(timestamp);

    final nameStyle = text.titleMedium;
    final metaStyle = text.labelSmall.copyWith(color: colors.textSecondary);

    final Widget middle = switch (layout) {
      AppBylineLayout.inline => Row(
        children: [
          Flexible(
            child: Text(
              name,
              style: nameStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(' · $meta', style: metaStyle),
        ],
      ),
      AppBylineLayout.stacked => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            style: nameStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            meta,
            style: metaStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      AppBylineLayout.trailingMeta => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            style: text.labelSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (department != null)
            Text(
              department!,
              style: text.bodySmall.copyWith(color: colors.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    };

    return Row(
      children: [
        AppAvatar(name: name, imageUrl: imageUrl, size: size),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: middle),
        if (layout == AppBylineLayout.trailingMeta) ...[
          const SizedBox(width: AppSpacing.sm),
          Text(
            meta,
            style: text.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ],
      ],
    );
  }
}
