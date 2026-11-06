# Authentication reference

Authentication is optional and disabled by default. ENABLE_AUTH=true with mock mode demonstrates sign-in from Settings, session restoration, logout and server-side write permissions. Items reads stay public.

| Email | Password | Permissions |
| --- | --- | --- |
| admin@example.com | demo1234 | items.read, items.write |
| viewer@example.com | demo1234 | items.read |

These are local fixtures, not real accounts. DemoAuthRepository uses BaseApi and SessionManager; it never persists passwords. Logout clears session token and legacy remembered credentials. Invalid restored tokens clear the local identity. The mock transport owns enforcement, so hiding a button is not the authorization boundary.

Real remote auth requires implementing AuthRepository and replacing both provider and bootstrap restoration. Env deliberately rejects enabling remote auth until that integration is supplied. Configure bearer/refresh behavior for your backend, clear sessions on terminal unauthorized responses, and test expired-token/concurrent-failure flows. Avoid recursive refresh calls through the same interceptor stack.

Recovery/OTP/reset workflows are deliberately omitted until your backend defines them. Biometrics should unlock an appropriate refresh/session credential, never replay a saved password. Configure platform permissions only after adopting that integration.
