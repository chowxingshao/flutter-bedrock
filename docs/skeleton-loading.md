# Skeleton loading

Use the included Skeletonizer engine and shared AppSkeletonizerScope. Render the actual shared controls with representative placeholder data so loading and loaded layouts stay aligned.

```dart
Skeletonizer(
  enabled: loading,
  child: AppListTile(title: item?.name ?? 'Sample record'),
)
```

A product-specific skeleton belongs beside its feature composition. The template does not ship a bespoke card-tile skeleton. Keep meaningful error/retry and empty states separate from loading; use AppLoadingIndicator when a skeleton adds no useful layout information. Respect reduced motion and accessible loading labels. The catalog feedback page demonstrates the shared loading primitives.
