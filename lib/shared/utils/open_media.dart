import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a media/attachment [url] in the device's default handler — the
/// browser, a PDF viewer, the video/media player, etc.
///
/// Use this for any attachment the app can't render inline (PDFs, documents,
/// video, audio, archives…). The backend serves attachments as absolute,
/// publicly reachable URLs (already resolved via `resolveMediaUrl`), so no
/// download step is needed. Shows an error snackbar when the URL is malformed
/// or no installed app can handle it.
Future<void> openMediaUrl(BuildContext context, String url) async {
  final failureMessage = context.l10n.mediaOpenFailed;
  final uri = Uri.tryParse(url);
  if (url.isEmpty || uri == null) {
    context.showErrorSnackBar(failureMessage);
    return;
  }

  try {
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      context.showErrorSnackBar(failureMessage);
    }
  } on Exception {
    if (context.mounted) context.showErrorSnackBar(failureMessage);
  }
}
