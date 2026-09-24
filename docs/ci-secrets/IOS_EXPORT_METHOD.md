# IOS_EXPORT_METHOD

- **Type:** Secret (repository) — not sensitive, but wired as a secret so
  it's optional (an unset secret reads as empty in the workflow and the step
  falls back to the default)
- **Used by:** `ci.yml` + `release.yml` → `ios` → *Import certificate and
  profile* (`options["method"] = os.environ.get("EXPORT_METHOD") or
  "app-store-connect"` when building `ExportOptions.plist`)
- **Format:** one of the enum values below

## What it is

The `xcodebuild`/`flutter build ipa` export method — determines what kind of
`.ipa` is produced and where it can be installed.

## How to obtain / regenerate

Not obtained from anywhere — you choose it based on distribution intent:

| Value | Use when |
| --- | --- |
| `app-store-connect` (default if unset) | Uploading to TestFlight / App Store — this is what `testflight-upload` expects. |
| `ad-hoc` | Installing on specific registered test devices without TestFlight. |
| `development` | Internal development builds signed with a development (not distribution) profile. |
| `enterprise` | In-house distribution under an Apple Developer Enterprise Program account. |

Most projects leave this unset (defaults to `app-store-connect`).

## How to set it in GitHub

```bash
gh secret set IOS_EXPORT_METHOD --body "app-store-connect"
```

Or: Settings → Secrets and variables → Actions → New repository secret. Can
be left unset entirely to take the default.

## Notes

- Must match the type of provisioning profile in
  `IOS_PROVISIONING_PROFILE_BASE64` (an App Store profile needs
  `app-store-connect`; an Ad Hoc profile needs `ad-hoc`, etc.) — a mismatch
  fails the IPA export step.
