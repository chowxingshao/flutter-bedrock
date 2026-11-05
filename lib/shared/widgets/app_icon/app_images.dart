import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon_data.dart';

/// Bundled illustration assets — not glyphs. Reach for [AppImages] instead
/// of a literal `assets/...` string, so every hand-drawn image path lives in
/// one place.
abstract final class AppImages {
  /// The default `AppEmptyState` illustration.
  static const AppImageData empty = AppImageData('assets/images/trash.png');

  static const AppImageData notification = AppImageData(
    'assets/images/notification.png',
  );

  static const AppImageData appointment = AppImageData(
    'assets/images/appointment.png',
  );

  static const AppImageData noMessage = AppImageData(
    'assets/images/no-message.png',
  );

  static const AppImageData photo = AppImageData('assets/images/photo.png');
}
