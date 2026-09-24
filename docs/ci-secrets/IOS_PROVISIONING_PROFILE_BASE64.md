# IOS_PROVISIONING_PROFILE_BASE64

- **Type:** Secret (repository)
- **Used by:** `ci.yml` + `release.yml` → `ios` → *Import certificate and
  profile* (decoded to
  `~/Library/MobileDevice/Provisioning Profiles/build.mobileprovision`, then
  its UUID and bundle id are read back out with `security cms -D` +
  `PlistBuddy` to fill `PROVISIONING_PROFILE_SPECIFIER` and
  `ExportOptions.plist` — no bundle id is hardcoded in the workflow)
- **Format:** base64 of a `.mobileprovision` file, single line, no wrapping

## What it is

The App Store distribution provisioning profile for your app's bundle id
(`PRODUCT_BUNDLE_IDENTIFIER` in the Xcode project), base64-encoded for CI.

## How to obtain / regenerate

1. [developer.apple.com](https://developer.apple.com/account/resources/profiles/list)
   → Profiles.
2. Find (or create) the **App Store** distribution profile for this app's
   bundle id, associated with the `IOS_CERTIFICATE_BASE64` distribution
   certificate.
3. Download the `.mobileprovision` file.
4. Encode it:
   ```bash
   base64 -w0 profile.mobileprovision > profile.b64   # macOS: base64 -i <file>
   ```

If the certificate above was ever revoked and reissued, this profile must be
regenerated too — a profile is invalidated when the certificate it
references is revoked.

## How to set it in GitHub

```bash
gh secret set IOS_PROVISIONING_PROFILE_BASE64 < profile.b64
```

Or: Settings → Secrets and variables → Actions → New repository secret.

## Notes

- Provisioning profiles expire (typically ~1 year) — an expired profile
  fails at the *Import certificate and profile* or IPA-build step with a
  signing error; regenerate and re-set this secret.
- Must match `IOS_CERTIFICATE_BASE64` (same distribution certificate) and
  the app's actual bundle id. Because the workflow extracts the profile's
  UUID and bundle id directly from the `.mobileprovision` file, a mismatch
  between this profile and your Xcode project's bundle id fails cleanly
  rather than silently signing with the wrong identity — see
  [15 · CI/CD](../15-ci-cd.md).
