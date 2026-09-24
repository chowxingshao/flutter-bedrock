# APP_STORE_CONNECT_KEY_ID

- **Type:** Secret (repository)
- **Used by:** `release.yml` → `testflight-upload` → *Upload with altool*
  (`--apiKey "$API_KEY_ID"`) — only runs when `ENABLE_STORE_UPLOAD` is `true`
- **Format:** short alphanumeric ID (e.g. `2X9R4HXF34`)

## What it is

The Key ID of an App Store Connect API key, identifying which key
`APP_STORE_CONNECT_PRIVATE_KEY` corresponds to.

## How to obtain / regenerate

1. [App Store Connect](https://appstoreconnect.apple.com/) → **Users and
   Access** → **Integrations** tab → **App Store Connect API**.
2. If no team key exists yet: **Generate API Key** → give it a name → choose
   an access role (**App Manager** is typically enough for uploads; avoid
   **Admin** unless needed) → **Generate**.
3. The Key ID is shown in the key's row in that list once created.
4. Download the private key **now** — see `APP_STORE_CONNECT_PRIVATE_KEY.md`;
   Apple only allows one download, ever, for a given key.

## How to set it in GitHub

```bash
gh secret set APP_STORE_CONNECT_KEY_ID --body "<key id>"
```

Or: Settings → Secrets and variables → Actions → New repository secret.

## Notes

- Always obtained together with `APP_STORE_CONNECT_ISSUER_ID` (same page)
  and `APP_STORE_CONNECT_PRIVATE_KEY` (same key, downloaded once).
- Only required once `ENABLE_STORE_UPLOAD` is `true`.
- If the key needs to be revoked, do so from the same Integrations page —
  then generate a replacement and update all three
  `APP_STORE_CONNECT_*` secrets together.
