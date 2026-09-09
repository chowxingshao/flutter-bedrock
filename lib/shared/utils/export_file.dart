import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Writes already-fetched [bytes] to a temp file named [fileName] and hands it
/// to the OS share/save sheet ("Save to Files" / share to another app).
///
/// Unlike `downloadMedia` (which fetches by public URL), this is for content
/// already pulled through an authenticated call (e.g. `BaseApi.getBytes` on a
/// role-gated report export) — the caller supplies the bytes and a MIME type
/// directly rather than this helper inferring them from a URL.
Future<void> exportFile(
  Uint8List bytes, {
  required String fileName,
  required String mimeType,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes);

  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
  );
}
