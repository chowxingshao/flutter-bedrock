# CI secrets — how to obtain each one

This folder is **committed** — it ships with the template. Unlike a
project's own secrets, there is nothing project-specific to protect here:
every file below is a generic, step-by-step "how do I get this value"
runbook with no real value ever written into it.

Each file covers one GitHub Actions secret (or, for `ENABLE_STORE_UPLOAD`, a
repository variable) used by [`ci.yml`](../../.github/workflows/ci.yml) or
[`release.yml`](../../.github/workflows/release.yml): what it is, how to
obtain or generate it, and how to set it in GitHub. The committed source of
truth for *what each secret does and what happens when it's absent* is
[`docs/15-ci-cd.md`](../15-ci-cd.md#secrets) — these files only add the
step-by-step that doesn't belong in that reference doc.

**When you fill these in for your own project, don't paste the actual
values here.** This folder stays instructions-only and tracked in git so
every project cloned from this template starts with the same onboarding
docs. Keep your own filled-in values in GitHub itself (`gh secret set`, or
Settings → Secrets and variables → Actions) and, if you want a local backup
copy for yourself, put it in a **git-ignored** location — see the note in
[15 · CI/CD](../15-ci-cd.md#secrets).

## Index

**Android signing** — `ci.yml` + `release.yml` → `android` → *Configure
signing*:
- [ANDROID_KEYSTORE_BASE64](ANDROID_KEYSTORE_BASE64.md)
- [ANDROID_KEYSTORE_PASSWORD](ANDROID_KEYSTORE_PASSWORD.md)
- [ANDROID_KEY_PASSWORD](ANDROID_KEY_PASSWORD.md)
- [ANDROID_KEY_ALIAS](ANDROID_KEY_ALIAS.md)

**iOS signing** — `ci.yml` + `release.yml` → `ios` → *Import certificate and
profile*:
- [IOS_CERTIFICATE_BASE64](IOS_CERTIFICATE_BASE64.md)
- [IOS_CERTIFICATE_PASSWORD](IOS_CERTIFICATE_PASSWORD.md)
- [IOS_PROVISIONING_PROFILE_BASE64](IOS_PROVISIONING_PROFILE_BASE64.md)
- [IOS_TEAM_ID](IOS_TEAM_ID.md)
- [IOS_EXPORT_METHOD](IOS_EXPORT_METHOD.md)

**Store uploads** — `release.yml`, only when `ENABLE_STORE_UPLOAD` is `true`:
- [PLAY_SERVICE_ACCOUNT_JSON](PLAY_SERVICE_ACCOUNT_JSON.md)
- [APP_STORE_CONNECT_KEY_ID](APP_STORE_CONNECT_KEY_ID.md)
- [APP_STORE_CONNECT_ISSUER_ID](APP_STORE_CONNECT_ISSUER_ID.md)
- [APP_STORE_CONNECT_PRIVATE_KEY](APP_STORE_CONNECT_PRIVATE_KEY.md)

**Variable:**
- [ENABLE_STORE_UPLOAD](ENABLE_STORE_UPLOAD.md)

## Adopting this in your own project

Every one of these secrets is optional (see [`docs/15-ci-cd.md`](../15-ci-cd.md#secrets)
— the whole pipeline is green with none of them set). Add them as you reach
each stage of setup: Android signing first (step 3 of
[15 · CI/CD → Adopting this in your own project](../15-ci-cd.md#adopting-this-in-your-own-project)),
then iOS signing once you have an Apple Developer account, then store
uploads only once you're ready to automate releases.
