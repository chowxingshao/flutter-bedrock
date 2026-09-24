# IOS_CERTIFICATE_BASE64

- **Type:** Secret (repository)
- **Used by:** `ci.yml` + `release.yml` → `ios` → *Import certificate and
  profile*
- **Format:** base64 of a `.p12` file, single line, no wrapping

## What it is

The Apple **Distribution** signing certificate (private key + cert, bundled
as a `.p12`), base64-encoded so it can live in a GitHub secret. CI decodes it
into a throwaway keychain and deletes that keychain when the job ends.

## How to obtain / regenerate

1. On a Mac, generate or locate an **Apple Distribution** certificate: either
   already installed in Keychain Access, or generated via
   [developer.apple.com](https://developer.apple.com/account/resources/certificates/list)
   (Certificates → + → Apple Distribution) and double-clicked to install.
2. Keychain Access → find the certificate under **My Certificates** → expand
   it to confirm a private key is nested under it (no private key = cannot
   export a usable `.p12`).
3. Right-click the certificate → **Export...** → format `Personal
   Information Exchange (.p12)` → set an export password (this becomes
   `IOS_CERTIFICATE_PASSWORD`) → save as `dist.p12`.
4. Encode it:
   ```bash
   base64 -w0 dist.p12 > cert.b64        # macOS: base64 -i dist.p12
   ```

If you don't have the private key (e.g. it was generated on a different Mac
and only the `.cer` was downloaded), the private key cannot be recovered —
revoke the old certificate and generate a new one via Keychain Access →
Certificate Assistant → Request a Certificate from a Certificate Authority,
then upload the resulting CSR at developer.apple.com.

## How to set it in GitHub

```bash
gh secret set IOS_CERTIFICATE_BASE64 < cert.b64
```

Or: Settings → Secrets and variables → Actions → New repository secret.

## Notes

- Pairs with `IOS_CERTIFICATE_PASSWORD` (the export password from step 3).
- Apple Distribution certificates expire (typically after ~1 year). When CI
  starts failing at *Import certificate and profile* with an
  expired-certificate error, regenerate from developer.apple.com and repeat
  this process — a new certificate usually also needs a re-issued
  provisioning profile (`IOS_PROVISIONING_PROFILE_BASE64`).
- Rotate (revoke old, issue new, re-export) if this `.p12` or its password is
  ever exposed.
