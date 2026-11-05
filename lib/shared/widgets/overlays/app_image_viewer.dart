import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/utils/download_media.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_button/app_icon_button.dart';
import 'package:flutter/material.dart';

/// Opens [url] full-screen in a pinch-to-zoom / pan viewer over a dark scrim,
/// with a close button. The shared way to "enlarge" any remote image (moment
/// media, attachments, event covers, …) — tap the barrier or the ✕ to dismiss.
Future<void> showImageViewer(BuildContext context, String url) {
  return showDialog<void>(
    context: context,
    barrierColor: AppColors.mediaBackdrop,
    builder: (_) => _AppImageViewer(url: url),
  );
}

/// Like [showImageViewer] but for already-decoded bytes (e.g. a decrypted
/// end-to-end-encrypted attachment, whose remote URL only serves ciphertext).
/// No download button — the server has no plaintext copy to fetch.
Future<void> showImageViewerFromProvider(
  BuildContext context,
  ImageProvider image,
) {
  return showDialog<void>(
    context: context,
    barrierColor: AppColors.mediaBackdrop,
    builder: (_) => _AppImageViewer(image: image),
  );
}

class _AppImageViewer extends StatelessWidget {
  const _AppImageViewer({this.url, this.image});

  final String? url;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final imageProvider = image;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 4,
              child: Center(
                child: imageProvider != null
                    ? Image(
                        image: imageProvider,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const AppIcon(
                          AppIcons.imageMissing,
                          color: AppColors.onMedia,
                        ),
                      )
                    : Image.network(
                        url!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const AppIcon(
                          AppIcons.imageMissing,
                          color: AppColors.onMedia,
                        ),
                      ),
              ),
            ),
          ),
          Positioned(
            top: AppSpacing.sm,
            right: AppSpacing.sm,
            child: SafeArea(
              child: Row(
                children: [
                  // No download for a bytes-only (encrypted) image — there's no
                  // plaintext URL the OS downloader could fetch.
                  if (url != null)
                    AppIconButton(
                      icon: AppIcons.download,
                      variant: AppButtonVariant.text,
                      // Content-over-media: stays legible regardless of theme,
                      // like the scrim it sits on. Not a themed AppTone.
                      foregroundColor: AppColors.onMedia,
                      tooltip: context.l10n.mediaDownload,
                      onPressed: () => downloadMedia(context, url!),
                    ),
                  AppIconButton(
                    icon: AppIcons.close,
                    variant: AppButtonVariant.text,
                    foregroundColor: AppColors.onMedia,
                    tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
