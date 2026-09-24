# IOS_CERTIFICATE_PASSWORD

- **Type:** Secret (repository)
- **Used by:** `ci.yml` + `release.yml` → `ios` → *Import certificate and
  profile* (`security import ... -P "$CERT_PASSWORD"`)
- **Format:** plaintext (whatever password you set during the `.p12` export)

## What it is

The password protecting the `.p12` file exported for `IOS_CERTIFICATE_BASE64`.
Not an Apple ID / account password — it's one you invent yourself at export
time in Keychain Access.

## How to obtain / regenerate

Not looked up anywhere — it's set by you in Keychain Access's **Export...**
dialog when creating the `.p12` (see `IOS_CERTIFICATE_BASE64.md`). If
forgotten, there is no recovery: re-export the `.p12` from Keychain Access
with a new password (the certificate itself doesn't need to change, only the
export), then update both this secret and `IOS_CERTIFICATE_BASE64` together
— re-exporting produces a new base64 blob too.

## How to set it in GitHub

```bash
gh secret set IOS_CERTIFICATE_PASSWORD --body "<password>"
```

Or: Settings → Secrets and variables → Actions → New repository secret.

## Notes

- Always re-export (and re-set both secrets) together — the password is
  tied to that specific `.p12` export, not the certificate in the abstract.
- Store in a password manager alongside the `.p12` backup.
