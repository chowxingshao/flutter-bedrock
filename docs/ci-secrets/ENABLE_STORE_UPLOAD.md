# ENABLE_STORE_UPLOAD

- **Type:** Variable (repository) — **not** a secret
- **Used by:** `release.yml` → `play-upload` and `testflight-upload` job-level
  `if: vars.ENABLE_STORE_UPLOAD == 'true'`
- **Format:** `'true'` | anything else (unset, `'false'`, empty — all treated
  as disabled)

## What it is

The single on/off switch for both store-upload jobs. While unset (or not
exactly `true`), a release tag still produces a signed GitHub Release with
attached AAB/APK/IPA, but nothing is sent to Google Play or TestFlight.

## How to obtain / regenerate

Nothing to obtain — this is a deliberate choice, not a credential. Set it to
`true` once:
- `PLAY_SERVICE_ACCOUNT_JSON` is set (for Play) and/or
- `APP_STORE_CONNECT_KEY_ID` / `_ISSUER_ID` / `_PRIVATE_KEY` are all set (for
  TestFlight), and
- for Play, you've wired an actual upload action into `release.yml`'s
  `play-upload` → *Upload* step — it ships as a deliberate stub (see
  [15 · CI/CD](../15-ci-cd.md#store-uploads)).

## How to set it in GitHub

```bash
gh variable set ENABLE_STORE_UPLOAD --body true
```

Or: Settings → Secrets and variables → Actions → **Variables** tab (not
Secrets) → New repository variable.

To disable again:

```bash
gh variable set ENABLE_STORE_UPLOAD --body false
```

## Notes

- This is a **variable**, set via `gh variable set` / the Variables tab —
  `gh secret set` will not work for it, and the workflow reads it as
  `vars.ENABLE_STORE_UPLOAD`, not `secrets.*`.
- Flipping this to `true` without the store secrets in place fails loudly
  (`play-upload`'s *Check credentials* step / `testflight-upload`'s upload
  step both hard-error on a missing secret) rather than silently skipping —
  by design.
