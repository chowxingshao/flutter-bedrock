import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';

/// Coarse file category, used to pick a type-specific icon, accent colour, and
/// short label (e.g. "PDF") for a file attachment — so a document reads as a
/// recognisable, friendly card instead of a plain box + filename.
enum AppFileKind {
  pdf('PDF'),
  word('DOC'),
  sheet('XLS'),
  slides('PPT'),
  csv('CSV'),
  text('TXT'),
  image('Image'),
  video('Video'),
  audio('Audio'),
  archive('ZIP'),
  generic('File')
  ;

  const AppFileKind(this.label);

  /// Short uppercase-ish label shown in the card subtitle (e.g. "PDF · 1.2 MB").
  final String label;
}

/// Classifies a file by its [contentType] (MIME) first, then its [fileName]
/// extension — tolerant of either being null.
AppFileKind appFileKindOf({String? fileName, String? contentType}) {
  final mime = contentType?.toLowerCase() ?? '';
  if (mime.startsWith('image/')) return AppFileKind.image;
  if (mime.startsWith('video/')) return AppFileKind.video;
  if (mime.startsWith('audio/')) return AppFileKind.audio;
  if (mime == 'application/pdf') return AppFileKind.pdf;

  switch (_extensionOf(fileName)) {
    case 'pdf':
      return AppFileKind.pdf;
    case 'doc':
    case 'docx':
    case 'rtf':
    case 'odt':
      return AppFileKind.word;
    case 'xls':
    case 'xlsx':
    case 'ods':
      return AppFileKind.sheet;
    case 'ppt':
    case 'pptx':
    case 'odp':
      return AppFileKind.slides;
    case 'csv':
      return AppFileKind.csv;
    case 'txt':
    case 'md':
    case 'log':
      return AppFileKind.text;
    case 'png':
    case 'jpg':
    case 'jpeg':
    case 'gif':
    case 'webp':
    case 'bmp':
    case 'heic':
      return AppFileKind.image;
    case 'mp4':
    case 'mov':
    case 'avi':
    case 'mkv':
    case 'webm':
      return AppFileKind.video;
    case 'mp3':
    case 'wav':
    case 'aac':
    case 'm4a':
    case 'flac':
    case 'ogg':
      return AppFileKind.audio;
    case 'zip':
    case 'rar':
    case '7z':
    case 'tar':
    case 'gz':
      return AppFileKind.archive;
  }

  // MIME fallbacks for office/other types whose extension wasn't decisive.
  if (mime.contains('word')) return AppFileKind.word;
  if (mime.contains('sheet') || mime.contains('excel')) {
    return AppFileKind.sheet;
  }
  if (mime.contains('presentation') || mime.contains('powerpoint')) {
    return AppFileKind.slides;
  }
  if (mime.contains('zip') || mime.contains('compressed')) {
    return AppFileKind.archive;
  }
  if (mime.startsWith('text/')) return AppFileKind.text;
  return AppFileKind.generic;
}

/// The type glyph for a [AppFileKind].
AppIconData appFileKindIcon(AppFileKind kind) => switch (kind) {
  AppFileKind.pdf => AppIcons.filePdf,
  AppFileKind.word => AppIcons.fileDoc,
  AppFileKind.sheet => AppIcons.fileXls,
  AppFileKind.slides => AppIcons.filePpt,
  AppFileKind.csv => AppIcons.fileCsv,
  AppFileKind.text => AppIcons.fileTxt,
  AppFileKind.image => AppIcons.fileImage,
  AppFileKind.video => AppIcons.fileVideo,
  AppFileKind.audio => AppIcons.fileAudio,
  AppFileKind.archive => AppIcons.fileArchive,
  AppFileKind.generic => AppIcons.file,
};

/// The [AppTone] family for a [AppFileKind] — drives [AppFileCard]'s default
/// tone (its icon badge + accent), preserving the pre-tone colour groupings
/// (PDF red, doc blue, sheet/csv green, slides/audio/archive amber).
AppTone appFileKindTone(AppFileKind kind) => switch (kind) {
  AppFileKind.pdf => AppTone.error,
  AppFileKind.word => AppTone.info,
  AppFileKind.sheet => AppTone.success,
  AppFileKind.slides => AppTone.warning,
  AppFileKind.csv => AppTone.success,
  AppFileKind.text => AppTone.secondary,
  AppFileKind.image => AppTone.info,
  AppFileKind.video => AppTone.primary,
  AppFileKind.audio => AppTone.warning,
  AppFileKind.archive => AppTone.warning,
  AppFileKind.generic => AppTone.secondary,
};

/// The accent colour for a [AppFileKind]. Reuses the semantic palette as
/// category accents (its red/blue/green/orange), so it stays theme-aware.
///
/// Kept as a direct colour lookup (rather than routed through
/// [appFileKindTone]) for callers outside [AppFileCard] that paint their own
/// compact file tile — `leave_detail_sheet.dart`'s `_FileBox` — and don't
/// otherwise need [AppTone].
Color appFileKindColor(AppFileKind kind, AppColors c) => switch (kind) {
  AppFileKind.pdf => c.error,
  AppFileKind.word => c.info,
  AppFileKind.sheet => c.success,
  AppFileKind.slides => c.warning,
  AppFileKind.csv => c.success,
  AppFileKind.text => c.textSecondary,
  AppFileKind.image => c.info,
  AppFileKind.video => c.primary,
  AppFileKind.audio => c.warning,
  AppFileKind.archive => c.warning,
  AppFileKind.generic => c.textSecondary,
};

/// Human-readable file size, e.g. `840 B`, `12 KB`, `1.2 MB`.
String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
}

String _extensionOf(String? fileName) {
  if (fileName == null) return '';
  final dot = fileName.lastIndexOf('.');
  if (dot < 0 || dot == fileName.length - 1) return '';
  return fileName.substring(dot + 1).toLowerCase();
}
