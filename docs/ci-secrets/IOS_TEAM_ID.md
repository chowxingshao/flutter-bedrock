# IOS_TEAM_ID

- **Type:** Secret (repository)
- **Used by:** `ci.yml` + `release.yml` → `ios` → *Import certificate and
  profile* (writes `DEVELOPMENT_TEAM = $TEAM_ID` into
  `ios/Flutter/Signing.xcconfig`, and `teamID` into `ExportOptions.plist`)
- **Format:** Apple Developer Team ID — exactly 10 alphanumeric characters

## What it is

The Apple Developer Program team ID that owns your app's bundle id,
certificate, and provisioning profile.

## How to obtain / regenerate

Not a rotating credential — it identifies the Apple Developer account/team
and does not change. Find it at either:

1. [developer.apple.com/account](https://developer.apple.com/account) →
   **Membership details** → Team ID.
2. Xcode → Settings → Accounts → select the team → Team ID is listed next to
   the team name.

For local development, the same value goes into your own (git-ignored)
`ios/Flutter/Signing.xcconfig`, copied from
[`Signing.example.xcconfig`](../../ios/Flutter/Signing.example.xcconfig).

## How to set it in GitHub

```bash
gh secret set IOS_TEAM_ID --body "<10-char team ID>"
```

Or: Settings → Secrets and variables → Actions → New repository secret.
(Stored as a secret here mainly for consistency with the other iOS signing
values, even though it is not itself sensitive — see Notes.)

## Notes

- This value is **not actually secret** in the sense of a password or key —
  it's a public-ish account identifier. It's kept as a GitHub *secret*
  rather than a variable only for symmetry with the certificate/profile
  secrets it's used alongside.
- Never changes unless the app moves to a different Apple Developer
  organization.
