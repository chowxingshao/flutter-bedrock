# Shared controls correction

User direction: preserve reusable component design, use shared widgets in app/catalog, remove product-specific compositions, and keep the motion engine ready for consumers. React Bedrock source was inspected at src/components/ui and src/features/example/components/item-form.tsx.

1. Add a failing reuse guard; replace raw fields/selects/cards/dialogs with existing shared equivalents. Test affected screens and catalog.
2. Remove author byline, Markdown, info card, chat/emoji composer, file card, avatar group, section headers and animated counter. Remove custom card/settings row compositions in favor of generic ListTile. Preserve motion tokens, Motor, flutter_animate, AppPressable and AppReveal.
3. Add missing reusable Material control wrappers: list/expansion tiles, radio group, sliders, segmented control, divider, tooltip, progress, banner/snackbar, tabs, navigation bar/rail/drawer, table/paginated table and inline calendar. Keep native layout primitives unwrapped. All styling inherits existing theme tokens.
4. Catalog all added controls with interactive state and use shared components in controls/screens. Preserve date/time and existing field designs. Add behavior tests and catalog coverage; verify no raw equivalent controls leak into application code.
5. Document exact Flutter/React mappings, removed compositions, component extension rules and motion examples. Analyze, format, full test, architecture/icon/native checks; compile native and run affected device flows if available. Commit logical corrections; do not push subsequent fixes without a new request.

Validation: 126 tests passed; analyzer clean; architecture/native/icon/format checks passed; physical Android CRUD and auth passed. Independent review issues fixed and calendar red/green verified. Catalog compiled/installed and Inputs visually inspected. iOS/pinned CI toolchain remain unavailable locally.
