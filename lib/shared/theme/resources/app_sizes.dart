/// Standard component sizes. (Figma `Sizing` collection.)
abstract final class AppSizes {
  /// Minimum tappable height for buttons/fields (accessibility).
  static const double controlHeight = 48;
  static const double minTapTarget = 32;
}

// NOTE: component-specific sizes (button heights, icon-button box, nav-bar
// height, …) do NOT live here — they're named consts inside their own component
// (e.g. `AppButtonStyle`, `AppBottomNavigationBar`). Only genuinely shared,
// cross-component sizing belongs in this file.
