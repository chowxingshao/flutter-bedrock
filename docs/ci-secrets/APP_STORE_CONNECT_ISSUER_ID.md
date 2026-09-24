# APP_STORE_CONNECT_ISSUER_ID

- **Type:** Secret (repository)
- **Used by:** `release.yml` → `testflight-upload` → *Upload with altool*
  (`--apiIssuer "$API_ISSUER_ID"`) — only runs when `ENABLE_STORE_UPLOAD` is
  `true`
- **Format:** UUID (e.g. `57246542-96fe-1a63-e053-0824d011072a`)

## What it is

The Issuer ID for the App Store Connect account/organization — shared across
*all* API keys for that account (unlike `APP_STORE_CONNECT_KEY_ID`, which is
per-key).

## How to obtain / regenerate

Not something you regenerate — it's a fixed property of the App Store
Connect account, shown on the same page used to create the API key:

1. [App Store Connect](https://appstoreconnect.apple.com/) → **Users and
   Access** → **Integrations** tab → **App Store Connect API**.
2. The **Issuer ID** is displayed near the top of that page (above the keys
   table), the same for every key on the account.

## How to set it in GitHub

```bash
gh secret set APP_STORE_CONNECT_ISSUER_ID --body "<issuer id>"
```

Or: Settings → Secrets and variables → Actions → New repository secret.

## Notes

- Does not need to change even if `APP_STORE_CONNECT_KEY_ID` /
  `APP_STORE_CONNECT_PRIVATE_KEY` are rotated — it identifies the account,
  not the key.
- Only required once `ENABLE_STORE_UPLOAD` is `true`.
