# Deep links

A link can open the app on a specific screen. Two forms work out of the box, and a third is an opt-in.

## Link format

| Form | Example |
| --- | --- |
| Custom scheme | `bedrock://app/items/1` |
| https (Android App Links, iOS Universal Links) | `https://links.example.com/items/1` |

Both open the go_router location `/items/1`, and a query string is kept (`bedrock://app/home?q=lamp`). The router's top-level `redirect` strips the scheme and host and routes on the path and query only. A link to a path with no route shows the not-found page.

The custom scheme needs the fixed `app` host. With `bedrock://items/1` the platform treats `items` as the host, and the router would see only `/1`.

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

A deep link opens its target alone. There is no list beneath the detail screen, so Back leaves the app instead of going to the list. Nest the routes if a product needs a parent page beneath.

## Checking by hand

Automated tests cover the routing (a link maps to the right screen and keeps its query). To check the platform wiring, run the app and open a link:

```bash
adb shell am start -W -a android.intent.action.VIEW -d "bedrock://app/items/1" <applicationId>
xcrun simctl openurl booted "bedrock://app/items/1"
```

Verifying App Links and Universal Links on a real domain and device is not covered by the template's CI.
