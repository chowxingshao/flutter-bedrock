# Mobile component catalog

Run flutter run -t lib/main_catalog.dart on Android/iOS. This entry point avoids application bootstrap, GetIt, auth, Firebase and database setup. It uses the same AppTheme and localization as the app.

The catalog contains actions, inputs, selection/date/time, surfaces, navigation, overlays, feedback, lists/tables and attachment guidance. Use the root controls to inspect system/light/dark, locale, radius, borders, density, text scale, RTL and reduced motion. Family pages expose disabled/loading states where relevant.

The catalog is finite. Component inventory records retained shared compositions separately from catalog coverage; native picker and attachment permissions need a real device and configured project integration. Charts, rich editors and product-specific messaging are extension areas. Do not claim every possible widget or every retained composition has a dedicated story.

Adding a component requires a matching family entry, token inheritance, meaningful state/behavior tests, and documentation. Prefer themed Flutter built-ins; create a wrapper when it adds a stable application contract.
