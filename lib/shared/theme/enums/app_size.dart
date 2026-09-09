/// A generic small/medium/large size tier, shared across components that
/// need one (Figma `size`). Each component maps the three tiers to its own
/// geometry — this enum stays a pure intent, deliberately size-free.
enum AppSize { small, medium, large }
