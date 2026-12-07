# Customization

Project appearance is developer configuration. User appearance is ThemeMode. Keep those separate.

`lib/shared/theme/brand_config.dart` defines the main knobs. Pass the same brand to light and dark:

```dart
const brand = BrandConfig(primary: Color(0xFF2563EB), radius: 12, borderWidth: 1, density: 1);
AppTheme.forBrightness(Brightness.light, brand: brand);
AppTheme.forBrightness(Brightness.dark, brand: brand);
```

Semantic colors live in AppColors and match Material ColorScheme. AppDesignTokens carries geometry into shared buttons/cards; ThemeData carries it into built-ins, inputs, and overlays. Defaults are neutral; semantic success/error/warning colors retain their meaning. Configure typography through AppTextStyles and local fontFamily; add bundled font declarations/assets to pubspec when needed. No font download is performed by theme construction.

Precedence: brand defaults → component defaults → explicit instance variant/shape/color overrides. An explicit pill remains a pill when radius changes. Size/density changes preserve at least 48 logical pixels for button touch targets. Large system text must remain enabled; do not force TextScaler.noScaling.

Use the semantic AppIcons catalog to change icon sets centrally. Use theme tokens for spacing, geometry and motion; add a named token rather than scattering literal values. Follow reduced-motion preferences via the existing AppMotion system.

Open the mobile catalog with `flutter run --flavor dev -t lib/main_catalog.dart`. Change radius/border/density and verify your actual shared widgets, not just their built-in counterparts. Test light/dark, disabled/error/loading/focus states, RTL, text scale and keyboard behavior before shipping a component.

CI's coverage floor (`dart run tool/check_coverage.dart --min 75` in `.github/workflows/ci.yml`) is measured with the demo features and their tests in place. If you delete them, measure again and set `--min` a few points under the new figure. Do not set it to 0.
