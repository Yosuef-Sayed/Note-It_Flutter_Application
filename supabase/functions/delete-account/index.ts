// Deletes the calling user's cloud account and all synced data.
// Rows cascade from auth.users; media objects are removed explicitly.
// Local data on the user's devices is untouched.
import { createClient } from "jsr:@supabase/supabase-js@2";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  const auth = req.headers.get("Authorization");
  if (!auth) return json(401, { error: "unauthorized" });
  const url = Deno.env.get("SUPABASE_URL")!;
  const userClient = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: auth } },
  });
  const { data: { user } } = await userClient.auth.getUser();
  if (!user) return json(401, { error: "unauthorized" });

  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  // Remove media objects under "<uid>/" (paged).
  for (;;) {
    const { data: objects } = await admin.storage.from("media").list(user.id, { limit: 100 });
    if (!objects || objects.length === 0) break;
    await admin.storage.from("media").remove(objects.map((o) => `${user.id}/${o.name}`));
    if (objects.length < 100) break;
  }
  const { error } = await admin.auth.admin.deleteUser(user.id);
  if (error) return json(500, { error: "delete_failed" });
  return json(200, { ok: true });
});
