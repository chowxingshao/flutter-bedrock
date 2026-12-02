# Deep links

A link can open the app on a specific screen. Two forms work out of the box, and a third is an opt-in.

## Link format

| Form | Example |
| --- | --- |
| Custom scheme | `bedrock://app/items/1` |
| https (Android App Links, iOS Universal Links) | `https://links.example.com/items/1` |

Both open the go_router location `/items/1`, and a query string is kept (`bedrock://app/home?q=lamp`). The router's top-level `redirect` strips the scheme and host and routes on the path and query only. A link to a path with no route shows the not-found page.

The custom scheme needs the fixed `app` host. With `bedrock://items/1` the platform treats `items` as the host, and the router would see only `/1`.

## Security

Any app can register the same custom scheme, so another app on the device may receive a `bedrock://` link instead of this one. Never put tokens, one-time codes or other secrets in a `bedrock://` link. Use a verified https link (Android App Links, iOS Universal Links) for those: the OS hands it only to the app the domain vouches for.

Treat every link as untrusted input. The router routes on the path and query only, and the route policy still asks for sign-in or a permission before a protected page opens.

## Where the values live

`tool/native_contract.json` is the single source:

```json
"deepLinks": {
  "scheme": "bedrock",
  "httpsHost": "links.example.com"
}
```

They are repeated in two native files, and `dart run tool/check_native_config.dart` fails (in CI too) if any of them drifts:

- `android/app/src/main/AndroidManifest.xml`: a `VIEW` intent filter for the scheme, an `android:autoVerify="true"` filter for the https host, and `flutter_deeplinking_enabled`.
- `ios/Runner/Info.plist`: `CFBundleURLTypes` with the scheme, and `FlutterDeepLinkingEnabled`.

Renaming a project with `tool/setup_project.dart` rewrites the scheme everywhere. Set the real https host in `tool/native_contract.json` and the manifest together.

## Android App Links

The https filter is `autoVerify`. For Android to open links without a chooser, host `https://<host>/.well-known/assetlinks.json` listing the app's package name and the SHA-256 fingerprint of the release signing certificate. An unverified link opens a chooser; it never breaks the build.

## iOS Universal Links (opt-in)

The template ships no entitlements file: Associated Domains needs a paid developer team, and would break device builds for a free personal team. The custom scheme works without it.

To enable Universal Links:

1. Create `ios/Runner/Runner.entitlements` with the key `com.apple.developer.associated-domains` set to `applinks:<host>`.
2. Set `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements` in every Runner build configuration.
3. Host `https://<host>/.well-known/apple-app-site-association` for the app's team and bundle id.

`check_native_config` checks the Universal Links host only when `Runner.entitlements` exists and declares `applinks:`. A file with other entitlements only (for example push) is fine; a different host fails the check.

## What a deep link opens

A deep link replaces the navigation stack, so the linked page (`/items/1`, `/items/1/edit`, `/items/new`, a generated feature page) opens alone, with nothing beneath it. The app handles that:

- The app-bar back button still shows on a linked page and goes Home. It comes from `AppScaffold(onBack: () => context.go(Routes.home))`: `onBack` adds the back button when the route cannot pop and runs only then; a page pushed normally pops as usual. An unsaved-changes guard still asks first.
- Deleting an item and saving a form leave with `context.popOrGoHome()` (`lib/app/router/navigation.dart`): they pop when a page is beneath and go Home when it is not. Discard in the unsaved-changes dialog does the same (`AppUnsavedChangesGuard(onDiscard: ...)`).
- Android system Back on a page with nothing beneath it closes the app, as for any root page; iOS has no system back, so the app-bar button is the way out.

Use `onBack` and `popOrGoHome()` on any new page that can be linked to. Nest the routes instead if a product needs a real parent page beneath (for example the list under a detail page).

## Checking by hand

Automated tests cover the routing (a link maps to the right screen and keeps its query). To check the platform wiring, run the app and open a link:

```bash
adb shell am start -W -a android.intent.action.VIEW -d "bedrock://app/items/1" <applicationId>
xcrun simctl openurl booted "bedrock://app/items/1"
```

Verifying App Links and Universal Links on a real domain and device is not covered by the template's CI.
