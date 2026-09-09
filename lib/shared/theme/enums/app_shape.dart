/// The corner treatment of a component (Figma `shape`): a [rounded] rectangle or
/// a fully-[pill] (stadium) shape.
///
/// Shared across every shaped component — the button, the form inputs, the
/// search bar — so the axis reads identically everywhere. It is deliberately
/// **radius-free**: the concrete corner radius differs per component (a button's
/// "rounded" is ~10, a field's is [AppRadius.md]), so each component maps the two
/// cases to its own radius in its own style, and this enum stays a pure intent.
enum AppShape { rounded, pill }
