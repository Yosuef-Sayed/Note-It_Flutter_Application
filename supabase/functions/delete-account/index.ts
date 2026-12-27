// Deletes the calling person's account and everything it holds: files first,
// then the account, which takes all its rows along. What is on their devices
// stays there.
import { admin, caller, failed, json, rpc } from "../_shared/server.ts";

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  const who = await caller(req);
  if (!who) return json(401, { error: "unauthorized" });
  try {
    // Other devices are signed out, so none of them uploads meanwhile.
    await admin().auth.admin.signOut(who.token, "global");
    for (;;) {
      const names = await rpc<string[]>("srv_media_of", { p_user: who.user.id });
      if (names.length === 0) break;
      const { data, error } = await admin().storage.from("media").remove(names);
      if (error) throw error;
      if (data.length === 0) throw new Error("files could not be removed");
    }
    const { error } = await admin().auth.admin.deleteUser(who.user.id);
    if (error) throw error;
    return json(200, { ok: true });
  } catch (e) {
    failed("delete-account", e);
    return json(500, { error: "delete_failed" });
  }
});
