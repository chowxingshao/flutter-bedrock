import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_file_card/app_file_card_style.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_with_container/app_icon_with_container.dart';

export 'package:flutter_bedrock/shared/widgets/app_file_card/app_file_card_style.dart'
    show
        AppFileKind,
        appFileKindColor,
        appFileKindIcon,
        appFileKindOf,
        appFileKindTone,
        formatFileSize;

/// A friendly, WhatsApp-style file attachment card: a type-coloured icon badge,
/// the filename, and a `TYPE · size` subtitle. Built on [AppCard]
/// (`AppCardVariant.outlined`) — a surface fill + hairline border, no shadow —
/// so it drops into a chat bubble, a list, or a sheet; the caller controls
/// width (constrain it inside an unbounded parent like a `Wrap`).
///
/// For image/video attachments prefer a real thumbnail; use this for documents
/// and any non-previewable file.
class AppFileCard extends StatelessWidget {
  const AppFileCard({
    required this.fileName,
    this.contentType,
    this.sizeBytes,
    this.onTap,
    this.trailing,
    this.tone,
    this.backgroundColor,
    this.foregroundColor,
    super.key,
  });

  final String fileName;

  /// MIME type, if known (e.g. `application/pdf`) — improves classification.
  final String? contentType;

  /// File size in bytes; when null (or 0) the size is omitted from the subtitle.
  final int? sizeBytes;

  final VoidCallback? onTap;

  /// Optional trailing widget (e.g. a download glyph).
  final Widget? trailing;

  /// Icon-badge tone; defaults to the file kind's tone (PDF red, doc blue,
  /// sheet/csv green, slides/audio/archive amber). Per-instance override;
  /// defaults to the colour resolved from [tone].
  final AppTone? tone;

  /// Card surface fill override; defaults to `appColors.surface`.
  final Color? backgroundColor;

  /// Icon-badge foreground override; defaults to the colour resolved from
  /// [tone].
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = context.appText;
    final kind = appFileKindOf(fileName: fileName, contentType: contentType);
    final resolvedTone = (tone ?? appFileKindTone(kind)).resolve(colors);

    final size = sizeBytes;
    final subtitle = size != null && size > 0
        ? '${kind.label} · ${formatFileSize(size)}'
        : kind.label;

    return AppCard(
      backgroundColor: backgroundColor,
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          AppIconWithContainer(
            icon: AppIcon(
              appFileKindIcon(kind),
              color: foregroundColor ?? resolvedTone.color,
            ),
            background: resolvedTone.container,
            shape: AppIconShape.rounded,
            radius: AppRadius.sm,
            // Figma spec: 44px; closest tier is the default AppSize.medium (40).
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  fileName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle,
                  style: text.labelSmall.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpacing.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}
