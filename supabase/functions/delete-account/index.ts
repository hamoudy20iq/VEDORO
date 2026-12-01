import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

async function removeUserFolder(admin: ReturnType<typeof createClient>, bucket: string, folder: string, depth = 0): Promise<void> {
  if (depth > 8) throw new Error("Storage folder nesting is unexpectedly deep");
  const storage = admin.storage.from(bucket);
  const files: string[] = [];
  let offset = 0;
  while (true) {
    const { data, error } = await storage.list(folder, { limit: 500, offset });
    if (error) throw new Error("Could not inspect account media in bucket " + bucket);
    const entries = data ?? [];
    for (const entry of entries) {
      const path = folder + "/" + entry.name;
      if (entry.id) files.push(path);
      else await removeUserFolder(admin, bucket, path, depth + 1);
    }
    if (entries.length < 500) break;
    offset += entries.length;
  }
  if (files.length) {
    const { error } = await storage.remove(files);
    if (error) throw new Error("Could not remove account media from bucket " + bucket);
  }
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") {
    return Response.json({ error: "Method not allowed" }, { status: 405, headers: corsHeaders });
  }

  try {
    const authorization = request.headers.get("Authorization");
    if (!authorization?.startsWith("Bearer ")) {
      return Response.json({ error: "Authentication required" }, { status: 401, headers: corsHeaders });
    }
    const body = await request.json().catch(() => ({}));
    if (body.confirmation !== "DELETE") {
      return Response.json({ error: "Explicit deletion confirmation required" }, { status: 400, headers: corsHeaders });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      return Response.json({ error: "Account deletion service is not configured" }, { status: 503, headers: corsHeaders });
    }

    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: userData, error: userError } = await userClient.auth.getUser();
    if (userError || !userData.user) {
      return Response.json({ error: "Invalid or expired session" }, { status: 401, headers: corsHeaders });
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const userId = userData.user.id;

    // Remove storage objects under this user's folder before deleting their auth row.
    const { data: buckets, error: bucketError } = await admin.storage.listBuckets();
    if (bucketError) throw new Error("Could not inspect account media storage");
    for (const bucket of buckets ?? []) {
      await removeUserFolder(admin, bucket.name, userId);
    }

    // These two relations use RESTRICT/NO ACTION references to auth.users.
    // Clear them first so account deletion cannot leave a dangling reference.
    const { error: giftsError } = await admin.from("live_gift_sends")
      .delete().or("sender_id.eq." + userId + ",receiver_id.eq." + userId);
    if (giftsError) throw giftsError;

    const { error: reviewedError } = await admin.from("verification_requests")
      .update({ reviewed_by: null }).eq("reviewed_by", userId);
    if (reviewedError) throw reviewedError;

    const { error: verificationError } = await admin.from("verification_requests")
      .delete().eq("user_id", userId);
    if (verificationError) throw verificationError;

    const { error: deleteError } = await admin.auth.admin.deleteUser(userId);
    if (deleteError) {
      console.error("Account deletion failed", deleteError);
      return Response.json({ error: "Account deletion failed. Please contact support." }, { status: 500, headers: corsHeaders });
    }
    return Response.json({ success: true }, { status: 200, headers: corsHeaders });
  } catch (error) {
    console.error("Account deletion error", error);
    return Response.json({ error: "Could not fully delete account data. Please retry or contact support." }, { status: 500, headers: corsHeaders });
  }
});
