# ANDROID_KEY_ALIAS

- **Type:** Secret (repository)
- **Used by:** `ci.yml` + `release.yml` → `android` → *Configure signing*
  (writes `keyAlias=` into `android/key.properties`)
- **Format:** plaintext (e.g. `upload`)

## What it is

The alias name of the signing key inside the upload keystore — identifies
*which* key in the `.jks` file to sign with (a keystore can hold more than
one).

## How to obtain / regenerate

1. If you have the keystore file and its store password, list its aliases:
   ```bash
   keytool -list -v -keystore upload-keystore.jks
   ```
   (prompts for the store password, then prints each alias).
2. Otherwise it's whatever was passed to `-alias` when the keystore was
   created with `keytool -genkey` — commonly `upload`.

## How to set it in GitHub

```bash
gh secret set ANDROID_KEY_ALIAS --body "<alias>"
```

Or: Settings → Secrets and variables → Actions → New repository secret.

## Notes

- Needed together with `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
  `ANDROID_KEY_PASSWORD`.
- Not secret in the cryptographic sense (it's just a label), but it's stored
  alongside the others as they're always used together.
