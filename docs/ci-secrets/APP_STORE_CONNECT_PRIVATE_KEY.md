# APP_STORE_CONNECT_PRIVATE_KEY

- **Type:** Secret (repository)
- **Used by:** `release.yml` → `testflight-upload` → *Upload with altool*
  (base64-decoded to `~/private_keys/AuthKey_<KEY_ID>.p8`, read by `xcrun
  altool`, then the directory is removed) — only runs when
  `ENABLE_STORE_UPLOAD` is `true`
- **Format:** base64 of the `AuthKey_<KEYID>.p8` file, single line, no
  wrapping

## What it is

The private key half of the App Store Connect API key identified by
`APP_STORE_CONNECT_KEY_ID`, used to authenticate the TestFlight upload
without a human Apple ID sign-in.

## How to obtain / regenerate

1. Generated alongside the Key ID — see `APP_STORE_CONNECT_KEY_ID.md` steps
   1–2 (App Store Connect → Users and Access → Integrations → App Store
   Connect API → Generate API Key).
2. Immediately after generating, click **Download API Key** — Apple shows
   this download option **exactly once**; the file is named
   `AuthKey_<KEYID>.p8` and cannot be re-downloaded later. If it's lost,
   the key itself must be revoked and a new one generated (with a new
   `APP_STORE_CONNECT_KEY_ID` too).
3. Encode it:
   ```bash
   base64 -w0 AuthKey_<KEYID>.p8 > authkey.b64   # macOS: base64 -i <file>
   ```

## How to set it in GitHub

```bash
gh secret set APP_STORE_CONNECT_PRIVATE_KEY < authkey.b64
```

Or: Settings → Secrets and variables → Actions → New repository secret.

## Notes

- **This is the one Apple lets you download only once.** Back up the raw
  `.p8` file itself (not just its base64 form) somewhere safe outside the
  repo the moment it's downloaded.
- Must correspond to the exact `APP_STORE_CONNECT_KEY_ID` recorded alongside
  it — a mismatched pair fails authentication.
- Rotate (revoke in App Store Connect, generate + download + re-encode a new
  key) if this value is ever exposed.
