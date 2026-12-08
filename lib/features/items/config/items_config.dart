import 'package:flutter_bedrock/core/remote_config/config_key.dart';

/// The Items feature's remote-config keys (docs/product-services.md).
abstract final class ItemsConfig {
  /// Shows the Items list's "New item" button. The demo flips it with
  /// Settings' "Dev: remote config hides New item".
  static const createEnabled = ConfigKey<bool>('items_create_enabled', true);
}
