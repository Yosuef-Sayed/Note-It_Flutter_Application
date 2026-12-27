// Google Play reports renewals, cancellations, failed payments and refunds
// here (Pub/Sub push). A message only says that something about a purchase has
// changed; the state itself is always asked for again.
//
// Secret: PLAY_PUSH_ACCOUNT, the email of the service account that signs the
// messages of the push subscription. Its audience is this function's address.
import { createRemoteJWKSet, jwtVerify } from "npm:jose@6.3.1";
import { body, failed, json } from "../_shared/server.ts";
import { checkGoogle, PACKAGE } from "../_shared/purchases.ts";
import { readNotification } from "../_shared/play_state.ts";

const keys = createRemoteJWKSet(new URL("https://www.googleapis.com/oauth2/v3/certs"));

async function isGoogle(req: Request): Promise<boolean> {
  const token = req.headers.get("authorization")?.match(/^Bearer (.+)$/i)?.[1];
  const account = Deno.env.get("PLAY_PUSH_ACCOUNT");
  if (!token || !account) return false;
  try {
    const { payload } = await jwtVerify(token, keys, {
      issuer: ["https://accounts.google.com", "accounts.google.com"],
      audience: `${Deno.env.get("SUPABASE_URL")}/functions/v1/play-notifications`,
    });
    return payload.email === account && payload.email_verified === true;
  } catch {
    return false;
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  if (!await isGoogle(req)) return json(401, { error: "unauthorized" });
  const b = await body(req);
  const token = readNotification((b?.message as Record<string, unknown> | undefined)?.data, PACKAGE);
  // Not about a subscription: nothing to do, and no reason to send it again.
  if (!token) return json(200, { ok: true });
  try {
    const outcome = await checkGoogle(token, null);
    if ("error" in outcome) console.warn("play-notifications", outcome.error);
    return json(200, { ok: true });
  } catch (e) {
    failed("play-notifications", e);
    // The account may have been deleted; that won't get better by retrying.
    if (e instanceof Error && e.message.includes(" 23503 ")) return json(200, { ok: true });
    return json(503, { error: "try_again" });
  }
});
