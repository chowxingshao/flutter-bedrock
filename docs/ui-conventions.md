# UI component conventions

The shared widget library follows React Bedrock's `components/ui` boundary: reusable controls live in `lib/shared/widgets`, while product-specific compositions live beside their feature screens. A component wraps a Flutter control and inherits central themes; it does not prescribe an author profile, chat composer, file attachment or product dashboard.

## Reuse first

Search `lib/shared/widgets` before building a screen. Use `AppTextField`, `AppTextArea`, `AppDropdownField`, `AppButton`, `AppListTile`, and the other shared controls rather than raw Material equivalents. Missing behavior belongs in the shared control when it applies to all consumers. `test/tool/shared_widget_usage_test.dart` enforces this boundary for app screens, features and the catalog.

Ordinary layout/text primitives (`Row`, `Column`, `Text`, `Padding`, `SizedBox`, slivers) stay native. Do not wrap a widget solely to rename it; control wrappers define the application-wide styling/behavior boundary and provide one place to evolve it. Native data descriptors such as `DataRow`, `DataCell` and `ButtonSegment` remain compatible with their shared control.

## Styling

Keep the existing semantic palette, typography and component themes. Shared inputs preserve their external labels, validation, padding and shape. Use `context.appColors` / `context.appText`, `AppIcons`, and theme configuration instead of screen-specific colors or independent field decorations. Branding and optional typography are configured at composition, without replacing shared component designs.

## Design tokens (enforced)

Spacing, radius, colours, font sizes, icon sizes and animation durations come from tokens; `dart run tool/check_design_tokens.dart` enforces it. The rules, examples and the `// token-ok: <reason>` escape hatch are in [styling rules](rules/styling.md).

## Add a control

1. Map it to a Flutter control and a real application need. Check the [inventory](component-inventory.md).
2. Add a focused component folder or join its existing family. Forward native focus, disabled state, keyboard and accessibility behavior.
3. Consume theme tokens rather than hardcoding a second style system.
4. Demonstrate it in the native catalog and use it in feature examples where relevant.
5. Test behavior, disabled/validation states and narrow/large-text layouts.

Shared loading/error/layout and motion helpers remain infrastructure. Feature-specific compositions, including author bylines, Markdown rendering, info/file cards, messaging/emoji pickers, avatar groups, section headers and prebuilt counters are intentionally absent.

See [motion](motion.md) to build your own animations with the included engines. Reach for the shared motion widgets (`lib/shared/widgets/motion/`) before building an animation; docs/motion.md says which one fits.
