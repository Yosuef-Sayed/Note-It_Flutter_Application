// Run by the database's own scheduler (see migration 4), which proves itself
// with a secret only the two share.
//
// Secrets for the morning emails: SMTP_USER and SMTP_PASSWORD, a Gmail address
// and an app password made for it.
import nodemailer from "npm:nodemailer@10.6.11";
import { admin, body, failed, json, rpc } from "../_shared/server.ts";
import { check } from "../_shared/purchases.ts";
import { type Digest, digest } from "../_shared/digest.ts";

async function digests() {
  const user = Deno.env.get("SMTP_USER"), pass = Deno.env.get("SMTP_PASSWORD");
  if (!user || !pass) return { skipped: "email is not set up" };
  const due = await rpc<Digest[]>("srv_digests_due");
  let sent = 0;
  if (due.length === 0) return { sent };
  // Ports 25 and 587 are closed to Edge Functions.
  const mail = nodemailer.createTransport({ host: "smtp.gmail.com", port: 465, secure: true, pool: true, maxConnections: 1, auth: { user, pass } });
  try {
    for (const d of due) {
      const m = digest(d);
      if (m) {
        try {
          await mail.sendMail({ from: { name: "Note It!", address: user }, to: { name: "", address: d.email }, ...m });
          sent++;
        } catch (e) {
          // An address that takes no mail must not hold up everyone after it.
          // Anything else (password, connection, daily limit) ends this round.
          const { code, responseCode = 0 } = e as { code?: string; responseCode?: number };
          if (code !== "EENVELOPE" || responseCode < 500) throw e;
          // The answer can contain the address, so only its number is logged.
          console.warn("undeliverable", responseCode);
        }
      }
      // Only now, so that whoever didn't get one is next in line again.
      await rpc("srv_digest_sent", { p_user: d.user_id, p_day: d.today });
    }
  } finally {
    mail.close();
  }
  return { sent };
}

async function purchases() {
  const due = await rpc<{ source: string; token: string }[]>("srv_purchases_to_check");
  let checked = 0;
  for (const p of due) {
    try {
      await check(p.source, p.token, null);
      checked++;
    } catch (e) {
      failed("purchase check", e);
    }
  }
  return { checked };
}

async function media() {
  const names = await rpc<string[]>("srv_orphan_media");
  if (names.length === 0) return { removed: 0 };
  const { data, error } = await admin().storage.from("media").remove(names);
  if (error) throw error;
  return { removed: data.length };
}

const jobs: Record<string, () => Promise<unknown>> = { digests, purchases, media };

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  const secret = req.headers.get("x-jobs-secret") ?? "";
  if (secret.length !== 64 || !await rpc<boolean>("srv_is_scheduler", { p_secret: secret })) {
    return json(401, { error: "unauthorized" });
  }
  const name = String((await body(req))?.job);
  const job = Object.hasOwn(jobs, name) ? jobs[name] : null;
  if (!job) return json(400, { error: "bad_request" });
  try {
    return json(200, await job());
  } catch (e) {
    failed("job", e);
    return json(500, { error: "failed" });
  }
});
