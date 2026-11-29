Deno.serve(async (req) => {
  const url = new URL(req.url);
  const result = url.searchParams.get("result") ?? "complete";
  const order = url.searchParams.get("order") ?? "";
  const target = "com.example.vedoro://payment-result?result=" + encodeURIComponent(result) + "&order=" + encodeURIComponent(order);
  const html = "<!doctype html><html lang='ar' dir='rtl'><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>VEDORO</title><body style='font-family:sans-serif;background:#100b18;color:white;display:grid;place-items:center;min-height:90vh;text-align:center'><main><h2>تمت العودة من بوابة الدفع</h2><p>يرجى الرجوع إلى تطبيق VEDORO وتحديث المحفظة للتحقق من حالة العملية.</p><a style='color:#b69aff' href='" + target + "'>العودة إلى VEDORO</a></main><script>location.href=" + JSON.stringify(target) + ";</script></body></html>";
  return new Response(html, { headers: { "Content-Type": "text/html; charset=utf-8" } });
});