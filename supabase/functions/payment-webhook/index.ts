import { createClient } from "npm:@supabase/supabase-js@2.58.0";

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
function decodeB64Url(value: string): Uint8Array {
  const normalized = value.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(value.length / 4) * 4, "=");
  return Uint8Array.from(atob(normalized), (c) => c.charCodeAt(0));
}
function decodeJson(value: string) {
  return JSON.parse(new TextDecoder().decode(decodeB64Url(value)));
}
async function verifyHs256(token: string, secret: string) {
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["verify"]);
  const valid = await crypto.subtle.verify("HMAC", key, decodeB64Url(parts[2]), new TextEncoder().encode(parts[0] + "." + parts[1]));
  return valid ? decodeJson(parts[1]) : null;
}
async function verifyQiSignature(payload: Record<string, unknown>, signature: string, pem: string) {
  const fields = [
    String(payload.paymentId ?? "-"),
    payload.amount ? String(payload.amount) + ".000" : "-",
    String(payload.currency ?? "-"),
    String(payload.creationDate ?? "-"),
    String(payload.status ?? "-"),
  ];
  const b64 = pem.replace(/-----BEGIN PUBLIC KEY-----|-----END PUBLIC KEY-----|\s/g, "");
  const der = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("spki", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]);
  return await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, Uint8Array.from(atob(signature), (c) => c.charCodeAt(0)), new TextEncoder().encode(fields.join("|")));
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "Method not allowed" });
  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) return json(500, { error: "Server configuration missing" });
  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const provider = new URL(req.url).searchParams.get("provider");

  try {
    const raw = await req.text();
    let requestId = "";
    let transactionId = "";
    let amount = 0;
    let currency = "";
    let success = false;

    if (provider === "qi_card") {
      const payload = JSON.parse(raw);
      const signature = req.headers.get("X-Signature");
      const publicKey = Deno.env.get("QICARD_WEBHOOK_PUBLIC_KEY");
      if (!signature || !publicKey || !await verifyQiSignature(payload, signature, publicKey)) {
        return json(401, { error: "Invalid QiCard webhook signature" });
      }
      requestId = String(payload.requestId ?? "");
      transactionId = String(payload.paymentId ?? "");
      amount = Math.round(Number(payload.amount));
      currency = String(payload.currency ?? "");
      success = String(payload.status ?? "").toUpperCase() === "SUCCESS";
    } else if (provider === "zaincash") {
      const payload = JSON.parse(raw);
      const token = String(payload.webhook_token ?? payload.token ?? "");
      const apiKey = Deno.env.get("ZAINCASH_API_KEY");
      if (!token || !apiKey) return json(401, { error: "ZainCash webhook is not configured" });
      const verified = await verifyHs256(token, apiKey);
      if (!verified) return json(401, { error: "Invalid ZainCash webhook signature" });
      const data = verified.data ?? verified;
      requestId = String(data.orderId ?? data.externalReferenceId ?? "");
      transactionId = String(data.transactionId ?? data.id ?? "");
      const rawAmount = data.amount?.value ?? data.amount;
      amount = Math.round(Number(rawAmount));
      currency = String(data.amount?.currency ?? data.currency ?? "IQD");
      success = String(data.status ?? verified.status ?? "").toUpperCase() === "SUCCESS";
    } else {
      return json(400, { error: "Unknown payment provider" });
    }

    if (!requestId || !transactionId || !Number.isFinite(amount) || amount <= 0 || currency !== "IQD") {
      return json(400, { error: "Invalid payment payload" });
    }
    const storedProvider = provider === "qi_card" ? "qi_card" : "zaincash";
    const { error } = await admin.rpc("complete_gem_topup_from_provider", {
      p_request_id: requestId, p_provider: storedProvider,
      p_gateway_transaction_id: transactionId, p_amount_minor: amount,
      p_currency: currency, p_success: success,
    });
    if (error) {
      console.error("Top-up settlement rejected", error.message);
      return json(409, { error: "Payment settlement rejected" });
    }
    return json(200, { received: true });
  } catch (error) {
    console.error("Webhook processing error", error);
    return json(500, { error: "Webhook processing failed" });
  }
});