# Component catalog

Run `flutter run --flavor dev -t lib/main_catalog.dart` on Android/iOS. The catalog uses the app's shared controls, themes and localization. It has an isolated Riverpod scope for UI navigation helpers and never boots GetIt, auth, Firebase or database services.

Families: actions; inputs (including autocomplete, selects, date/time/range and inline calendar); selection; surfaces; navigation/tabs; overlays; feedback/states/skeletons; list/table/pagination; motion; and API scenarios. Root controls change appearance, locale, radius, borders, density, text scale, RTL and reduced motion.

This is a demonstration of `lib/shared/widgets`, not a separate set of raw Flutter examples. Add every new shared control to the matching family. Domain-specific components belong in features. The [inventory](component-inventory.md) lists exact mappings and deliberate mobile differences from React Bedrock.
