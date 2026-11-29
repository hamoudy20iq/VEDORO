# VEDORO payment gateway setup

## Enabled payment paths

- ZainCash wallet checkout: server-side payment session creation.
- QiCard hosted checkout: Visa/Mastercard/SuperQi according to the merchant terminal configuration.
- Direct carrier billing: UI is reserved for Zain, Asiacell and Korek, but the options remain disabled until VEDORO has a signed carrier/aggregator agreement and the provider's production API contract and credentials. No SIM balance is charged by the current build.

## Supabase Edge Function secrets

Set these in Supabase Dashboard -> Edge Functions -> Secrets. Never place them in Flutter, GitHub source, or a public client.

### Shared

- PAYMENT_RETURN_URL (optional; defaults to https://<project-ref>.supabase.co/functions/v1/payment-return)

### ZainCash

- ZAINCASH_CLIENT_ID
- ZAINCASH_CLIENT_SECRET
- ZAINCASH_API_KEY (used to verify signed callback/webhook JWTs)
- ZAINCASH_SERVICE_TYPE (optional; defaults to VEDORO)
- ZAINCASH_BASE_URL (optional; defaults to the UAT API https://pg-api-uat.zaincash.iq; set the production base only after merchant onboarding)

ZainCash must register the production webhook URL:
https://<project-ref>.supabase.co/functions/v1/payment-webhook?provider=zaincash

### QiCard

- QICARD_TERMINAL_ID
- QICARD_USERNAME
- QICARD_PASSWORD
- QICARD_API_BASE_URL (optional; defaults to UAT https://uat-sandbox-3ds-api.qi.iq/api/v1)
- QICARD_WEBHOOK_PUBLIC_KEY (the RSA public key supplied by QiCard support, PEM format)

QiCard notification URL:
https://<project-ref>.supabase.co/functions/v1/payment-webhook?provider=qi_card

QiCard's acquirer must enable the terminal and webhook and provide its public key. Do not accept callbacks until signature verification is configured.

## Current safety behavior

- The mobile app never receives provider secrets or card data.
- Prices and gem counts are revalidated on the server.
- The payment webhook validates the provider signature and compares request ID, provider, amount and currency.
- A database function locks the top-up row and credits the wallet and ledger in one transaction; duplicate callbacks for the same successful transaction do not credit twice.
- Redirects alone never credit gems.
- Carrier billing deliberately returns a not-configured response until the actual operator/aggregator integration is supplied.

## Before production

1. Complete ZainCash and QiCard merchant onboarding and obtain production credentials.
2. Add the secrets above in Supabase Edge Function Secrets.
3. Register the HTTPS webhook URLs with both providers.
4. Configure QiCard's public key and confirm its signature payload format with the acquiring team.
5. Test success, failure, timeout, duplicate webhook, wrong amount, and wrong-currency cases in provider UAT.
6. Obtain a separate carrier-billing contract and API specification for each supported Iraqi operator before enabling its UI option.
