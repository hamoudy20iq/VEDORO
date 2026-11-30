import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

function base64Url(input: Uint8Array | string): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : input;
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

async function getFcmAccessToken(account: Record<string, string>): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64Url(JSON.stringify({
    iss: account.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const unsigned = header + "." + claims;
  const pem = account.private_key.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const keyBytes = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", keyBytes,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)));
  const assertion = unsigned + "." + base64Url(signature);
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!response.ok) throw new Error("FCM OAuth failed: " + response.status);
  const data = await response.json();
  return data.access_token as string;
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok");
  if (request.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const expectedSecret = Deno.env.get("VEDORO_PUSH_WEBHOOK_SECRET");
  if (!expectedSecret || request.headers.get("x-vedoro-push-secret") !== expectedSecret) {
    return new Response("Unauthorized", { status: 401 });
  }
  try {
    const payload = await request.json();
    const record = payload.record ?? payload.new ?? payload;
    const recipientId = record.recipient_id;
    if (typeof recipientId !== "string" || !recipientId) {
      return new Response("Missing recipient_id", { status: 400 });
    }
    const serviceAccountRaw = Deno.env.get("FCM_SERVICE_ACCOUNT");
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRole = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!serviceAccountRaw || !supabaseUrl || !serviceRole) {
      return new Response("Push service is not configured", { status: 503 });
    }
    const serviceAccount = JSON.parse(serviceAccountRaw);
    const supabase = createClient(supabaseUrl, serviceRole, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: devices, error } = await supabase.from("device_push_tokens")
      .select("push_token").eq("user_id", recipientId);
    if (error) throw error;
    if (!devices?.length) return Response.json({ sent: 0, reason: "no_registered_devices" });

    const accessToken = await getFcmAccessToken(serviceAccount);
    let sent = 0;
    const failures: number[] = [];
    for (const device of devices) {
      const response = await fetch(
        "https://fcm.googleapis.com/v1/projects/" + serviceAccount.project_id + "/messages:send",
        {
          method: "POST",
          headers: { authorization: "Bearer " + accessToken, "content-type": "application/json" },
          body: JSON.stringify({
            message: {
              token: device.push_token,
              notification: {
                title: String(record.title ?? "VEDORO"),
                body: String(record.message ?? "لديك إشعار جديد"),
              },
              data: { notification_id: String(record.id ?? "") },
              android: { priority: "HIGH", notification: { channel_id: "vedoro_notifications" } },
            },
          }),
        },
      );
      if (response.ok) sent++;
      else failures.push(response.status);
    }
    return Response.json({ sent, failed: failures.length, failure_statuses: failures });
  } catch (error) {
    console.error("push delivery failed", error);
    return new Response("Push delivery failed", { status: 500 });
  }
});
