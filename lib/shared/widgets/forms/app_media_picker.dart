import 'dart:io';

import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/utils/pick_media.dart' as pick_media;
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_button/app_icon_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_field_label.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_image_viewer.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// A reusable attachment picker for forms that upload files (the multipart
/// `files` field on POST requests, e.g. leave attachments or Moments photos).
///
/// Layout: a header row with the always-visible [label] on the left and a set of
/// add-actions on the right — **take a photo**, **pick images**, (when
/// [allowVideo]) **add media** (images + videos), and (when [allowFiles])
/// **pick a document**. Below the header, the picked files render as tiles;
/// tapping an image tile opens it full-screen.
///
/// Set [allowVideo] to `false` for pickers whose backend category rejects video
/// (e.g. announcements) — this drops the images+videos action, leaving only the
/// two image-only actions so users can't pick a video that would fail to upload.
///
/// Set [allowFiles] to `true` (default `false`, so existing callers are
/// unchanged) to add a document-picking action backed by `file_picker` — for
/// categories whose backend accepts arbitrary files (e.g. meeting attachments).
///
/// It's **controlled**: the parent owns the [files] list and rebuilds when
/// [onChanged] fires.
///
/// ```dart
/// AppMediaPicker(
///   label: l10n.leaveAttachmentsLabel,
///   files: _attachments,
///   maxFiles: 5,
///   onChanged: (files) => setState(() => _attachments = files),
/// )
/// ```
class AppMediaPicker extends StatelessWidget {
  const AppMediaPicker({
    required this.files,
    required this.onChanged,
    this.label,
    this.isRequired = false,
    this.maxFiles = 9,
    this.maxReachedMessage,
    this.emptyMessage,
    this.allowVideo = true,
    this.allowFiles = false,
    super.key,
  });

  /// The currently selected files (owned by the parent).
  final List<XFile> files;

  /// Called with the new selection whenever the user adds or removes a file.
  final ValueChanged<List<XFile>> onChanged;

  /// Heading shown at the start of the action row (always visible).
  final String? label;

  /// When true, the label shows a red `*` to mark the field mandatory.
  final bool isRequired;

  /// The maximum number of files allowed. Add actions disable once reached.
  final int maxFiles;

  /// Optional message shown (as an info snackbar) when the user picks more files
  /// than the remaining room allows; the extras are dropped.
  final String? maxReachedMessage;

  /// Text shown under the header when nothing has been added yet. Defaults to a
  /// localized "Nothing added yet."
  final String? emptyMessage;

  /// When false, hides the images+videos action (leaving the two image-only
  /// actions) so no video can be picked. Use for categories that reject video.
  final bool allowVideo;

  /// When true, adds a document-picking action (`file_picker`) so non-media
  /// files (PDF/etc.) can be attached too.
  final bool allowFiles;

  // No resource token covers a thumbnail tile's size — named locally.
  static const double _tileSize = 100;

  Future<void> _takePhoto(BuildContext context) async {
    final shot = await ImagePicker().pickImage(source: ImageSource.camera);
    if (shot == null || !context.mounted) return;
    _add(context, [shot]);
  }

  Future<void> _pickImages(BuildContext context) async {
    final picked = await ImagePicker().pickMultiImage();
    if (picked.isEmpty || !context.mounted) return;
    _add(context, picked);
  }

  Future<void> _pickMedia(BuildContext context) async {
    final picked = await ImagePicker().pickMultipleMedia();
    if (picked.isEmpty || !context.mounted) return;
    _add(context, picked);
  }

  Future<void> _pickDocuments(BuildContext context) async {
    final picked = await pick_media.pickDocuments();
    if (picked.isEmpty || !context.mounted) return;
    _add(context, picked);
  }

  void _add(BuildContext context, List<XFile> picked) {
    final room = maxFiles - files.length;
    onChanged([...files, ...picked.take(room)]);
    if (picked.length > room && maxReachedMessage != null && context.mounted) {
      context.showInfoSnackBar(maxReachedMessage!);
    }
  }

  void _remove(int index) => onChanged([...files]..removeAt(index));

  @override
  Widget build(BuildContext context) {
    final text = context.appText;
    final colors = context.appColors;
    final atMax = files.length >= maxFiles;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: DefaultTextStyle.merge(
                style: text.bodyLarge.copyWith(color: colors.textSecondary),
                child:
                    fieldLabel(context, label, isRequired: isRequired) ??
                    const SizedBox.shrink(),
              ),
            ),
            _ActionButton(
              icon: AppIcons.camera,
              onTap: atMax ? null : () => _takePhoto(context),
            ),
            _ActionButton(
              icon: AppIcons.photo,
              onTap: atMax ? null : () => _pickImages(context),
            ),
            if (allowVideo)
              _ActionButton(
                icon: AppIcons.add,
                onTap: atMax ? null : () => _pickMedia(context),
              ),
            if (allowFiles)
              _ActionButton(
                icon: AppIcons.attachment,
                onTap: atMax ? null : () => _pickDocuments(context),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (files.isEmpty)
          Text(
            emptyMessage ?? context.l10n.mediaPickerEmpty,
            style: text.bodyMedium.copyWith(color: colors.textSecondary),
          )
        else
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (var i = 0; i < files.length; i++)
                _FileTile(
                  file: files[i],
                  size: _tileSize,
                  onRemove: () => _remove(i),
                  onView: () => _viewImage(context, files[i]),
                ),
            ],
          ),
      ],
    );
  }
}

/// A round icon action in the picker's header row.
class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, this.onTap});

  final AppIconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // AppIconButton already falls back to the muted disabled tokens when
    // onPressed is null, matching the enabled/disabled colours above.
    return AppIconButton(
      icon: icon,
      variant: AppButtonVariant.text,
      onPressed: onTap,
    );
  }
}

/// Opens a picked **image** full-screen with pinch-to-zoom. No-op for non-images.
void _viewImage(BuildContext context, XFile file) {
  if (_kindForName(file.name) != _MediaKind.image) return;
  showImageViewerFromProvider(context, FileImage(File(file.path)));
}

/// The coarse category of a picked file, used to choose how to render its tile.
enum _MediaKind { image, video, file }

_MediaKind _kindForName(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  const images = {'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic', 'heif'};
  const videos = {'mp4', 'mov', 'avi', 'mkv', 'webm', 'm4v', '3gp'};
  if (images.contains(ext)) return _MediaKind.image;
  if (videos.contains(ext)) return _MediaKind.video;
  return _MediaKind.file;
}

/// A single picked file: an image thumbnail (tap to view full-screen) or a typed
/// icon tile, each with a remove badge.
class _FileTile extends StatelessWidget {
  const _FileTile({
    required this.file,
    required this.size,
    required this.onRemove,
    this.onView,
  });

  final XFile file;
  final double size;
  final VoidCallback onRemove;
  final VoidCallback? onView;

  // No resource token covers a corner-pinned badge's negative offset — named
  // locally.
  static const double _removeBadgeOffset = -6;

  @override
  Widget build(BuildContext context) {
    final kind = _kindForName(file.name);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (kind == _MediaKind.image)
          AppPressable.ink(
            onTap: onView,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Image.file(
                File(file.path),
                width: size,
                height: size,
                fit: BoxFit.cover,
              ),
            ),
          )
        else
          _IconTile(size: size, kind: kind, name: file.name),
        Positioned(
          right: _removeBadgeOffset,
          top: _removeBadgeOffset,
          child: Semantics(
            button: true,
            label: context.l10n.mediaPickerRemove(file.name),
            child: AppPressable.ink(
              intensity: AppPressIntensity.strong,
              onTap: onRemove,
              customBorder: const CircleBorder(),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: context.appColors.error,
                  shape: BoxShape.circle,
                ),
                child: AppIcon(
                  AppIcons.close,
                  size: AppIconSize.xs,
                  color: context.appColors.onError,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A bordered tile showing a type icon and the filename for non-image files.
class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.size,
    required this.kind,
    required this.name,
  });

  final double size;
  final _MediaKind kind;
  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final icon = switch (kind) {
      _MediaKind.video => AppIcons.video,
      _ => AppIcons.file,
    };
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border),
        color: colors.surfaceVariant,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(icon, color: colors.textSecondary),
          const SizedBox(height: AppSpacing.xs),
          Text(
            name,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: context.appText.labelSmall.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
