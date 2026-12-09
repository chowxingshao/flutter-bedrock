# Component inventory

The reference is React Bedrock's `src/components/ui`. The Flutter equivalents below wrap native controls and share central styling. Screens/catalog consume these wrappers. Layout primitives remain native. Every component listed here has a story in the catalog ([component catalog](component-catalog.md)), or, for a few behavior-only widgets such as AppUnsavedChangesGuard, a reasoned exemption.

| Family | Shared component | Flutter basis / React counterpart |
| --- | --- | --- |
| Actions | AppButton, AppIconButton, AppFloatingActionButton | Material buttons / Button |
| Labels and text | AppFieldLabel, AppTextField, AppTextArea | TextFormField / Label, Input, Textarea |
| Unsaved changes | AppUnsavedChangesGuard | PopScope + AppConfirmDialog / useUnsavedChangesWarning |
| Select | AppDropdownField | DropdownMenu / Select |
| Suggestions | AppAutocomplete | Autocomplete / combobox-style input |
| Search | AppSearchBar | SearchBar / search Input |
| Boolean | AppCheckbox, AppSwitch | CheckboxListTile, Switch / Checkbox, Switch |
| Exclusive choice | AppRadioGroup | RadioGroup + RadioListTile / RadioGroup |
| Selection | AppChoiceChips, AppSegmentedButton, AppFilterChip | ChoiceChip, SegmentedButton, FilterChip |
| Numeric range | AppSlider, AppRangeSlider | Slider, RangeSlider |
| Date/time | AppDatePicker, AppTimePicker, AppDateTimePicker, showAppDateRangePicker, AppCalendar | Native date/time/range dialogs, CalendarDatePicker / Calendar, DatePicker |
| Surfaces | AppCard, AppDivider, AppExpansionTile | Card, Divider, ExpansionTile / Card, Separator |
| Rows | AppListTile | ListTile |
| Avatar/status | AppAvatar, AppBadge, AppChip | CircleAvatar, Badge, Chip / Avatar, Badge |
| Icons | AppIcon, AppIcons | HugeIcons with shared sizing / Icon |
| Navigation | AppNavigationBar, AppNavigationRail, AppNavigationDrawer, AppTabs | NavigationBar/Rail/Drawer, TabBar + TabBarView / Tabs, mobile navigation |
| Tables | AppTable, AppPaginatedTable | DataTable, PaginatedDataTable / Table, DataTable, pagination |
| Overlays | AppMenu, AppTooltip, AppCustomDialog, AppConfirmDialog, showAppBottomSheet | MenuAnchor, Tooltip, Dialog, modal sheet / DropdownMenu, Tooltip, Dialog, AlertDialog, Sheet |
| Feedback | AppBanner, AppOfflineBanner, AppSavedDataBanner, showAppSnackBar, AppProgressIndicator, AppLoadingIndicator | MaterialBanner, SnackBar, progress / alert, notifications, Spinner |
| Loading | Skeleton, AppSkeletonizerScope | Skeletonizer / Skeleton |
| Infrastructure | AppScaffold, native app bar/bottom navigation helpers, async/list/state helpers, AppBuildErrorView (release build-error fallback) | Shared layout, state/error/retry and navigation contracts |
| Motion | AppMotion, AppPressable, AppReveal, AppContentTransition, AppShake, AppPop, AppPulse, AppCountUp, AppSwap, AppExpand, AppTextHero | Motor, flutter_animate and native transitions; reduced-motion aware |

## Removed compositions

Author byline, Markdown, info card/tile, file card, chat composer/emoji picker, avatar group, section headers, animated counter, bespoke card/settings rows, active-filter bar and plugin media-picker field are removed. Consumers compose their own product UI in `features/<feature>/presentation`. Optional native media utilities remain available without a prescribed UI.

## Mobile adaptations

Browser breadcrumb/popover patterns are not mandatory mobile controls: use native routes, menus, dialogs and sheets. List pagination can use AppButton or AppPaginatedTable depending on presentation. Flutter Form and the shared validated fields provide the form contract; Row/Column/Text and native table/segment descriptors are not renamed wrappers. Charts and rich-text editors remain consumer integrations. This is a finite control inventory, not a claim to wrap Flutter's entire rendering/layout catalog.
