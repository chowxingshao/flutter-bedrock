# Per-flavor Firebase config (iOS)

Push is opt-in. To turn it on for a flavor, put that flavor's
`GoogleService-Info.plist` (Firebase console → project settings → the iOS app
whose bundle id matches the flavor) in its folder:

| Flavor | File | Bundle id |
| --- | --- | --- |
| dev | `ios/config/dev/GoogleService-Info.plist` | `<base id>.dev` |
| staging | `ios/config/staging/GoogleService-Info.plist` | `<base id>.stg` |
| prod | `ios/config/prod/GoogleService-Info.plist` | `<base id>` |

The Runner build phase "Copy Firebase config" copies the file for the flavor
being built into the app, and prints a note and does nothing when it is
absent. `.gitignore` ignores `GoogleService-Info.plist` by default; remove
that line if your team commits these files (they are app-specific, not
secret). Android's equivalent is `android/app/src/<flavor>/google-services.json`.
See docs/deployment.md#flavors.
