# ANDROID_KEY_PASSWORD

- **Type:** Secret (repository)
- **Used by:** `ci.yml` + `release.yml` → `android` → *Configure signing*
  (writes `keyPassword=` into `android/key.properties`)
- **Format:** plaintext (the key password chosen with `keytool -genkey`)

## What it is

The password protecting the specific key alias inside the keystore (as
opposed to the keystore file itself — `ANDROID_KEYSTORE_PASSWORD`). Often the
same value as the store password, but not necessarily — `keytool -genkey`
prompts for both separately.

## How to obtain / regenerate

Not something you look up — whatever password was set for this alias when
the keystore was created. Check:

1. A local (git-ignored) `android/key.properties` — the `keyPassword=` line.
2. A password manager entry saved at keystore-creation time.

## How to set it in GitHub

```bash
gh secret set ANDROID_KEY_PASSWORD --body "<password>"
```

Or: Settings → Secrets and variables → Actions → New repository secret.

## Notes

- Needed together with `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
  `ANDROID_KEY_ALIAS`.
- Store this in a password manager, not just in a text file.
