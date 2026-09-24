# PLAY_SERVICE_ACCOUNT_JSON

- **Type:** Secret (repository)
- **Used by:** `release.yml` → `play-upload` → *Check credentials* /
  *Upload* — only runs when the `ENABLE_STORE_UPLOAD` variable is `true`.
  The `Upload` step is a deliberate stub in this template; wire your chosen
  upload action here (see [15 · CI/CD](../15-ci-cd.md#store-uploads))
- **Format:** the full JSON key file contents, pasted as-is (GitHub secrets
  handle multi-line values fine — no base64 needed)

## What it is

Credentials for a Google Cloud service account that has been granted API
access in Google Play Console, letting CI upload AAB builds without a human
signing in.

## How to obtain / regenerate

1. [Google Play Console](https://play.google.com/console) → **Setup** → **API
   access** → link (or confirm linkage to) a Google Cloud project.
2. In that Cloud project's
   [IAM & Admin → Service Accounts](https://console.cloud.google.com/iam-admin/serviceaccounts),
   either use an existing service account or **Create Service Account**.
3. Back in Play Console's API access page, grant that service account
   **Release manager** (or a narrower custom) permission for this app.
4. In Cloud Console, open the service account → **Keys** tab → **Add Key** →
   **Create new key** → type **JSON** → downloads a `.json` file
   automatically (this is a one-time download — the private key is not
   retrievable again afterward).
5. Copy the full contents of that JSON file.

## How to set it in GitHub

```bash
gh secret set PLAY_SERVICE_ACCOUNT_JSON < service-account.json
```

Or: Settings → Secrets and variables → Actions → New repository secret,
pasting the full JSON body.

## Notes

- Only required once the `ENABLE_STORE_UPLOAD` variable is set to `true` —
  until then `play-upload` doesn't run and this secret is unused.
- If the JSON key is ever exposed, revoke it immediately from the Cloud
  Console service account's **Keys** tab (do not delete the service account
  itself if Play Console permissions are attached to it — just rotate the
  key) and create a new one.
- Scope the service account's Play Console role as narrowly as your release
  process allows (Release manager is broader than most projects need).
