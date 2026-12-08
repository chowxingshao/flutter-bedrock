# Deep links

A link can open the app on a specific screen. Two forms work out of the box, and a third is an opt-in.

## Link format

| Form | Example |
| --- | --- |
| Custom scheme | `bedrock://app/items/1` |
| https (Android App Links, iOS Universal Links) | `https://links.example.com/items/1` |

Each flavor has its own scheme and host so a link opens exactly one install: dev `bedrockdev://` and `dev.links.example.com`, staging `bedrockstg://` and `stg.links.example.com`, prod `bedrock://` and `links.example.com`. The examples below use prod.

Both open the go_router location `/items/1`, and a query string is kept (`bedrock://app/home?q=lamp`). The router's top-level `redirect` strips the scheme and host and routes on the path and query only. A link to a path with no route shows the not-found page.

The custom scheme needs the fixed `app` host. With `bedrock://items/1` the platform treats `items` as the host, and the router would see only `/1`.

## Security

Any app can register the same custom scheme, so another app on the device may receive a `bedrock://` link instead of this one. Never put tokens, one-time codes or other secrets in a `bedrock://` link. Use a verified https link (Android App Links, iOS Universal Links) for those: the OS hands it only to the app the domain vouches for.

Treat every link as untrusted input. The router routes on the path and query only, and the route policy still asks for sign-in or a permission before a protected page opens.

## Where the values live

`tool/native_contract.json` is the single source, per flavor:

```json
"flavors": {
  "dev":     { "deepLinkScheme": "bedrockdev", "linkHost": "dev.links.example.com" },
  "staging": { "deepLinkScheme": "bedrockstg", "linkHost": "stg.links.example.com" },
  "prod":    { "deepLinkScheme": "bedrock",    "linkHost": "links.example.com" }
}
```

(The contract's flavor entries also hold the id suffix, name and icon.) The values are repeated in the native flavor settings, and `dart run tool/check_native_config.dart` fails (in CI too) if any drifts:

- Android: each `productFlavors` block's `manifestPlaceholders` (`deepLinkScheme`, `linkHost`); `AndroidManifest.xml` uses `${deepLinkScheme}` and `${linkHost}` in its `VIEW` and `autoVerify` filters, plus `flutter_deeplinking_enabled`.
- iOS: `DEEP_LINK_SCHEME` and `LINK_HOST` in `ios/Flutter/<Config>-<flavor>.xcconfig`; `Info.plist` `CFBundleURLSchemes` is `$(DEEP_LINK_SCHEME)`, plus `FlutterDeepLinkingEnabled`.

Renaming a project with `tool/setup_project.dart` rewrites every flavor's scheme. Set the real hosts in the contract, the Gradle blocks and the xcconfig files together.

## Notification taps

With `ENABLE_PUSH=true`, tapping a notification opens the page its data payload names in `deepLink`. The app starts push after its first frame (`App` in `lib/app/app.dart`), then `PushTapRouter` (`lib/app/router/push_tap_router.dart`) handles every tap, including the one that cold-started the app.

- **Format:** an app-relative path such as `/items/42`, with an optional query (`/home?q=lamp`). Send the path, not a URL: every absolute URL is ignored, this app's own scheme and link host included.
- **Navigation:** tabs (`/home`, `/settings`) open with `go`. Any other route is pushed over the page the user is on, so Back returns there and an open form is kept. A cold-start tap opens over Home, once the router has parsed its first route.
- **Sign-in and permissions:** the route policy applies as for any link. A signed-out user goes to login and comes back to the page after signing in (if the route is `returnable`); a missing permission shows the forbidden page.
- **Ignored taps:** a missing or malformed `deepLink`, an absolute URL, or a path with no `RoutePolicy` does nothing beyond opening the app. The log shows `Push tap ignored: <deepLink>`, with the link cut to 200 characters and control characters shown as `?`.
- **No `deepLink`:** to open a page from entity ids instead (for example `itemId`), extend `pushTapLocation` in `lib/app/router/push_tap_location.dart`.
- **Testing:** `test/app/router/push_tap_routing_test.dart` drives taps through a fake `PushTapSource`; `test/app/router/push_tap_router_test.dart` pins the cold-start wait. No flavor ships Firebase files, so real pushes are not tested on an emulator.

## Android App Links

The https filter is `autoVerify`. For Android to open links without a chooser, host `https://<host>/.well-known/assetlinks.json` listing the app's package name and the SHA-256 fingerprint of the release signing certificate. An unverified link opens a chooser; it never breaks the build.

## iOS Universal Links (opt-in)

The template ships no entitlements file: Associated Domains needs a paid developer team, and would break device builds for a free personal team. The custom scheme works without it.

To enable Universal Links:

1. Create `ios/Runner/Runner.entitlements` with the key `com.apple.developer.associated-domains` set to `applinks:$(LINK_HOST)`; Xcode fills in each flavor's host.
2. Set `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements` in all nine Runner build configurations.
3. Host `https://<host>/.well-known/apple-app-site-association` on each flavor's host for that flavor's bundle id.

`check_native_config` checks the entitlements only when `Runner.entitlements` exists and declares `applinks:`; a file with other entitlements only (for example push) is fine; the value must be `applinks:$(LINK_HOST)`.

## What a deep link opens

A deep link replaces the navigation stack, so the linked page (`/items/1`, `/items/1/edit`, `/items/new`, a generated feature page) opens alone, with nothing beneath it. The app handles that:

- The app-bar back button still shows on a linked page and goes Home. It comes from `AppScaffold(onBack: () => context.go(Routes.home))`: `onBack` adds the back button when the route cannot pop and runs only then; a page pushed normally pops as usual. An unsaved-changes guard still asks first.
- Deleting an item and saving a form leave with `context.popOrGoHome()` (`lib/app/router/navigation.dart`): they pop when a page is beneath and go Home when it is not. Discard in the unsaved-changes dialog does the same (`AppUnsavedChangesGuard(onDiscard: ...)`).
- Android system Back on a page with nothing beneath it closes the app, as for any root page; iOS has no system back, so the app-bar button is the way out.

Use `onBack` and `popOrGoHome()` on any new page that can be linked to. Nest the routes instead if a product needs a real parent page beneath (for example the list under a detail page).

## Checking by hand

Automated tests cover the routing (a link maps to the right screen and keeps its query). To check the platform wiring, run the app and open a link:

```bash
adb shell am start -W -a android.intent.action.VIEW -d "bedrockstg://app/items/1" com.example.flutterbedrock.stg
xcrun simctl openurl booted "bedrockstg://app/items/1"
```

Only the staging install opens a `bedrockstg://` link; use `bedrockdev://` or `bedrock://` for the others.

Verifying App Links and Universal Links on a real domain and device is not covered by the template's CI.
