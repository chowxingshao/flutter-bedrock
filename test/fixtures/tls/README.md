# TLS test fixtures

Self-signed certificates for `localhost` / `127.0.0.1`, used only by the pinning tests. The private keys are test-only and protect nothing.

Generated with OpenSSL 3.2.3:

```bash
openssl req -x509 -newkey rsa:2048 -nodes -keyout rsa_key.pem -out rsa_cert.pem -days 36500 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout ec_key.pem -out ec_cert.pem -days 36500 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
```

Expected SPKI pins (`test/support/tls_fixtures.dart`), computed with:

```bash
openssl x509 -in rsa_cert.pem -pubkey -noout | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary | openssl enc -base64
```

- `rsa_cert.pem`: `hDNM8RXZ7xilMRfAZ34r1/WxY2uzAifxPUdrARDnEoc=`
- `ec_cert.pem`: `r2H+ZgB7eC4qvLPOCJe1Mi5pHS6jFkrmTm3Az9wK4Jw=`

Regenerating changes both pins; update the constants and this file together.
