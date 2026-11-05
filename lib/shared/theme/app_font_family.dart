/// A curated, user-selectable app font. Orthogonal to [AppColorScheme] —
/// picked independently in Profile and threaded into [AppThemeSpec.of]'s
/// `fontFamily`.
enum AppFontFamily {
  /// The design system's currently shipped default (`kAppFontFamily`) — kept
  /// as the controller's default selection so an untouched preference
  /// reproduces today's look exactly.
  montserrat,
  fredoka,
  nunito,
  inter,
  manrope,
  poppins,

  /// The OS default font — `googleName` is `null` so no Google Fonts lookup
  /// runs.
  system
  ;

  /// Human-readable name for the picker sheet. [system]'s label is localized
  /// separately by the picker (see `FontPickerSheet`) — the rest are proper
  /// nouns, kept plain like `AppColorScheme.label`'s swatch names.
  String get label => switch (this) {
    AppFontFamily.montserrat => 'Montserrat',
    AppFontFamily.fredoka => 'Fredoka',
    AppFontFamily.nunito => 'Nunito',
    AppFontFamily.inter => 'Inter',
    AppFontFamily.manrope => 'Manrope',
    AppFontFamily.poppins => 'Poppins',
    AppFontFamily.system => 'System default',
  };

  /// The Google Fonts family name to resolve via `GoogleFonts.getFont`, or
  /// `null` for [system] (falls through to the platform default).
  String? get googleName => switch (this) {
    AppFontFamily.montserrat => 'Montserrat',
    AppFontFamily.fredoka => 'Fredoka',
    AppFontFamily.nunito => 'Nunito',
    AppFontFamily.inter => 'Inter',
    AppFontFamily.manrope => 'Manrope',
    AppFontFamily.poppins => 'Poppins',
    AppFontFamily.system => null,
  };
}
