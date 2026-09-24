# ANDROID_KEYSTORE_PASSWORD

- **Type:** Secret (repository)
- **Used by:** `ci.yml` + `release.yml` → `android` → *Configure signing*
  (writes `storePassword=` into `android/key.properties`)
- **Format:** plaintext (the `storePassword` chosen with `keytool -genkey`)

## What it is

The password protecting the upload keystore (`upload-keystore.jks`) itself,
as opposed to the key alias inside it (`ANDROID_KEY_PASSWORD`).

## How to obtain / regenerate

Not something you look up — it's whatever password was set when the
keystore was created (`keytool -genkey`'s first password prompt). Check:

1. A local (git-ignored) `android/key.properties` on any machine that has
   done a local release build — the `storePassword=` line.
2. A password manager entry, if one was saved when the keystore was made.

If both this and `ANDROID_KEY_PASSWORD` are lost and the keystore cannot be
unlocked any other way, the keystore is effectively unusable and the app
cannot be updated on Play under its existing signature — there is no
recovery path, which is why backing up both the keystore file and its
passwords matters.

## How to set it in GitHub

```bash
gh secret set ANDROID_KEYSTORE_PASSWORD --body "<password>"
```

Or: Settings → Secrets and variables → Actions → New repository secret.

## Notes

- Needed together with `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_PASSWORD`,
  `ANDROID_KEY_ALIAS` — CI writes all four into `android/key.properties`.
- Store this in a password manager alongside the keystore backup.
