// Called by the app after a purchase, with its proof, or without one to look
// again at the purchases the account already has. The app is never believed:
// the store is asked, and what it says is what counts.
import { body, caller, failed, json, rpc } from "../_shared/server.ts";
import { check, NotSetUp, type Outcome } from "../_shared/purchases.ts";

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  const who = await caller(req);
  if (!who) return json(401, { error: "unauthorized" });
  const b = await body(req);
  if (!b) return json(400, { error: "bad_request" });
  try {
    if (b.token === undefined) {
      const known = await rpc<{ source: string; token: string }[]>("srv_tokens_of", { p_user: who.user.id });
      for (const p of known) await check(p.source, p.token, who.user.id);
      return json(200, { ok: true });
    }
    const source = { android: "google_play", ios: "app_store" }[String(b.platform)];
    if (!source || typeof b.token !== "string" || b.token === "" || b.token.length > 12_000) {
      return json(400, { error: "bad_request" });
    }
    const outcome: Outcome = await check(source, b.token, who.user.id);
    return json("ok" in outcome ? 200 : outcome.error === "other_account" ? 409 : 402, outcome);
  } catch (e) {
    failed("verify-purchase", e);
    return json(e instanceof NotSetUp ? 503 : 502, { error: e instanceof NotSetUp ? "not_set_up" : "store_unavailable" });
  }
});
