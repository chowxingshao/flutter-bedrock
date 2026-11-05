import 'dart:io';

import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Downloads the media (image or video) at [url] and hands it to the OS
/// share/save sheet — which offers "Save to Photos" / "Save to Files" / share to
/// another app.
///
/// The app has no gallery-saver dependency, so this is the cross-platform way to
/// let the user keep media. Moment/attachment media are served as public,
/// already-resolved absolute URLs (the same ones `Image.network` loads), so a
/// plain fetch works — no auth needed, but this still goes through the app's
/// shared [BaseApi]/Dio client (Dio treats an absolute URL as-is regardless of
/// its configured base URL) rather than a one-off client. Shows an error
/// snackbar on failure.
Future<void> downloadMedia(BuildContext context, String url) async {
  final failureMessage = context.l10n.mediaDownloadFailed;
  final uri = Uri.tryParse(url);
  if (url.isEmpty || uri == null) {
    context.showErrorSnackBar(failureMessage);
    return;
  }

  final result = await getIt<BaseApi>().getBytes(url);
  final bytes = switch (result) {
    Success(:final value) => value,
    Failure() => null,
  };
  if (bytes == null || bytes.isEmpty) {
    if (context.mounted) context.showErrorSnackBar(failureMessage);
    return;
  }

  try {
    final name = _fileName(uri);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes);

    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: _mimeType(name))]),
    );
  } on Exception {
    if (context.mounted) context.showErrorSnackBar(failureMessage);
  }
}

/// The saved file's name — the URL's last path segment when it has an extension,
/// else a timestamped `.jpg` fallback.
String _fileName(Uri uri) {
  final segment = uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? '';
  if (segment.contains('.')) return segment;
  return 'image_${DateTime.now().millisecondsSinceEpoch}.jpg';
}

String _mimeType(String name) => switch (name.split('.').last.toLowerCase()) {
  'png' => 'image/png',
  'gif' => 'image/gif',
  'webp' => 'image/webp',
  'heic' => 'image/heic',
  'mp4' => 'video/mp4',
  'mov' => 'video/quicktime',
  'webm' => 'video/webm',
  _ => 'image/jpeg',
};
