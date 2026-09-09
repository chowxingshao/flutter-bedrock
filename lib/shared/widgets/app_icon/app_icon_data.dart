/// The data behind an [AppIcon]: either a Huge Icons glyph or a bundled image.
///
/// Not yet wired up — [AppIcon] and the [AppIcons] / [AppImages] catalogs
/// still use the old `typedef AppIconData = List<List<dynamic>>` in
/// `app_icon.dart`. This sealed union lands first so later commits can flip
/// the type without touching the ~146 catalog entries or the 39 files that
/// declare an `AppIconData`-typed field.
///
/// `sealed` restricts subtyping to this library but still lets an exhaustive
/// `switch` dispatch on it everywhere else — so adding a third case (e.g.
/// `AppSvgData`) later turns every non-exhaustive switch into a compile
/// error, which is the point.
sealed class AppIconData {
  const AppIconData();
}

/// A Huge Icons glyph — SVG path data (`List<List<dynamic>>`), not Flutter's
/// `IconData`. Wrap a raw glyph constant only inside the `AppIcons` catalog;
/// call sites reach for `AppIcons.home`, never the underlying glyph token.
final class AppGlyphData extends AppIconData {
  const AppGlyphData(this.glyph);

  final List<List<dynamic>> glyph;
}

/// A bundled image asset path, e.g. `assets/images/trash.png`.
final class AppImageData extends AppIconData {
  const AppImageData(this.asset);

  final String asset;
}
