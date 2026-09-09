import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

/// Picks images and/or videos from the gallery, centralising the one
/// `image_picker` call so screens/widgets don't touch `ImagePicker` directly
/// (see the `AppMediaPicker` form field, which is the picker for forms). Used by
/// non-form surfaces like the chat composer. Returns an empty list if cancelled.
Future<List<XFile>> pickGalleryMedia() => ImagePicker().pickMultipleMedia();

/// Picks one or more documents (PDF/etc.) via `file_picker`, for non-form
/// surfaces that need document attachments (e.g. the meeting notes composer;
/// see `AppMediaPicker`'s `allowFiles` for the form-field equivalent). Returns
/// an empty list if cancelled.
Future<List<XFile>> pickDocuments() async {
  final files = await FilePicker.pickFiles();
  return [
    for (final f in files)
      if (f.path != null) XFile(f.path!, name: f.name),
  ];
}
