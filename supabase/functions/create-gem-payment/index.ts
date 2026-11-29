import { createClient } from "npm:@supabase/supabase-js@2.58.0";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
const prices: Record<number, number> = { 5: 110, 10: 220, 20: 440, 30: 660, 40: 870, 60: 1310, 139: 3100, 210: 4600 };
function required(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error("إعداد بوابة الدفع غير مكتمل: " + name);
  return value;
}
function amountFor(gems: number): number {
  if (prices[gems]) return prices[gems];
  if (Number.isInteger(gems) && gems > 0 && gems <= 100000) return gems * 22;
  throw new Error("باقة الجواهر غير صالحة");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "Method not allowed" });
  const authHeader = req.headers.get("Authorization");
  if (!authHeader) return reply(401, { error: "يلزم تسجيل الدخول" });

  const url = required("SUPABASE_URL");
  const anonKey = required("SUPABASE_ANON_KEY");
  const serviceKey = required("SUPABASE_SERVICE_ROLE_KEY");
  const userClient = createClient(url, anonKey, { global: { headers: { Authorization: authHeader } } });
  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData.user) return reply(401, { error: "جلسة المستخدم غير صالحة" });

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return reply(400, { error: "طلب غير صالح" }); }
  const provider = String(body.provider ?? "");
  const gems = Number(body.gems);
  let amount: number;
  try { amount = amountFor(gems); } catch (e) { return reply(400, { error: String(e) }); }

  if (provider !== "zaincash" && provider !== "qi_card") {
    return reply(503, {
      error: "الدفع المباشر من رصيد الشريحة غير مفعّل بعد. نحتاج عقداً وبيانات API من شركة الاتصالات أو مزوّد Carrier Billing قبل خصم أي رصيد.",
      code: "CARRIER_BILLING_NOT_CONFIGURED",
    });
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const requestId = crypto.randomUUID();
  const paymentMethod = provider === "qi_card" ? "card_or_superqi" : "zaincash_wallet";
  const { error: insertError } = await admin.from("gem_topup_requests").insert({
    id: requestId, user_id: userData.user.id, provider, amount_minor: amount,
    currency: "IQD", gems_requested: gems, status: "pending",
    external_reference_id: requestId, payment_method: paymentMethod,
  });
  if (insertError) return reply(500, { error: "تعذر إنشاء طلب الدفع", details: insertError.message });

  try {
    let checkoutUrl = "";
    let transactionId = "";
    const returnBase = Deno.env.get("PAYMENT_RETURN_URL") ?? (url + "/functions/v1/payment-return");

    if (provider === "zaincash") {
      const base = Deno.env.get("ZAINCASH_BASE_URL") ?? "https://pg-api-uat.zaincash.iq";
      const tokenResponse = await fetch(base + "/oauth2/token", {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body: new URLSearchParams({
          grant_type: "client_credentials",
          client_id: required("ZAINCASH_CLIENT_ID"),
          client_secret: required("ZAINCASH_CLIENT_SECRET"),
          scope: "payment:read payment:write reverse:write reverse:read",
        }),
      });
      const tokenData = await tokenResponse.json();
      if (!tokenResponse.ok || !tokenData.access_token) throw new Error("تعذر المصادقة مع ZainCash");

      const initResponse = await fetch(base + "/api/v2/payment-gateway/transaction/init", {
        method: "POST",
        headers: { Authorization: "Bearer " + tokenData.access_token, "Content-Type": "application/json" },
        body: JSON.stringify({
          language: "ar", externalReferenceId: requestId, orderId: requestId,
          serviceType: Deno.env.get("ZAINCASH_SERVICE_TYPE") ?? "VEDORO",
          amount: { value: String(amount), currency: "IQD" },
          redirectUrls: {
            successUrl: returnBase + "?result=success&order=" + requestId,
            failureUrl: returnBase + "?result=failure&order=" + requestId,
          },
        }),
      });
      const data = await initResponse.json();
      if (!initResponse.ok) throw new Error("تعذر إنشاء عملية ZainCash: " + (data.message ?? initResponse.status));
      checkoutUrl = String(data.redirectUrl ?? data.data?.redirectUrl ?? "");
      transactionId = String(data.transactionId ?? data.data?.transactionId ?? data.id ?? "");
    } else {
      const base = Deno.env.get("QICARD_API_BASE_URL") ?? "https://uat-sandbox-3ds-api.qi.iq/api/v1";
      const basic = btoa(required("QICARD_USERNAME") + ":" + required("QICARD_PASSWORD"));
      const response = await fetch(base + "/payment", {
        method: "POST",
        headers: {
          Authorization: "Basic " + basic,
          "X-Terminal-Id": required("QICARD_TERMINAL_ID"),
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          requestId, amount, currency: "IQD", locale: "ar_IQ",
          finishPaymentUrl: returnBase + "?result=complete&order=" + requestId,
          notificationUrl: url + "/functions/v1/payment-webhook?provider=qi_card",
          appChannel: true,
          additionalInfo: { product: "VEDORO_GEMS", gems: String(gems), userId: userData.user.id },
        }),
      });
      const data = await response.json();
      if (!response.ok) throw new Error("تعذر إنشاء عملية QiCard: " + (data.error?.description ?? response.status));
      checkoutUrl = String(data.formUrl ?? "");
      transactionId = String(data.paymentId ?? "");
    }

    if (!checkoutUrl || !transactionId) throw new Error("بوابة الدفع لم تُرجع رابط الدفع ورقم العملية");
    const { error: updateError } = await admin.from("gem_topup_requests").update({
      gateway_transaction_id: transactionId, provider_reference: transactionId, checkout_url: checkoutUrl,
    }).eq("id", requestId);
    if (updateError) throw new Error("تعذر حفظ بيانات الدفع");
    return reply(200, { request_id: requestId, checkout_url: checkoutUrl, provider, amount, currency: "IQD", gems });
  } catch (error) {
    await admin.from("gem_topup_requests").update({ status: "failed", verified_at: new Date().toISOString() }).eq("id", requestId);
    return reply(503, { error: error instanceof Error ? error.message : "تعذر بدء عملية الدفع" });
  }
});