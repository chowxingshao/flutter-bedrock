# ANDROID_KEYSTORE_BASE64

- **Type:** Secret (repository)
- **Used by:** `ci.yml` + `release.yml` → `android` → *Configure signing*
- **Format:** base64 of the `.jks` keystore file, single line, no wrapping

## What it is

The base64-encoded upload keystore that signs release Android builds
(AAB/APK). CI decodes it back to `android/app/upload-keystore.jks`, which is
git-ignored.

## How to obtain / regenerate

If your project already has an upload keystore, reuse it — **never generate
a new one for a project that has already published to Play**; a new
keystore cannot update an app already published under the old one's
signature.

Generating a new one (new app, never published):

```bash
keytool -genkey -v -keystore upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then encode it:

```bash
# Git Bash / macOS / Linux
base64 -w0 upload-keystore.jks > keystore.b64   # macOS: base64 -i <file>
```

```powershell
# PowerShell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Set-Content -NoNewline keystore.b64
```

## How to set it in GitHub

```bash
gh secret set ANDROID_KEYSTORE_BASE64 < keystore.b64
```

Or: Settings → Secrets and variables → Actions → New repository secret.

## Notes

- **Back up the `.jks` file itself outside the repo** (password manager
  vault, encrypted drive) the moment it's created. Losing it permanently
  blocks all future updates to the app on Google Play under its existing
  listing; Google Play App Signing can help recover from this, but only if
  it was enabled before the loss.
- Pairs with `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`,
  `ANDROID_KEY_ALIAS` — all four are read from the same keystore/alias.
