// The Edge Functions as they are deployed, against the real database rules on
// a throwaway Postgres. Only the outside world is played here: Google, the
// sign-in server and file storage.
//
//   npx deno@2.9.10 test -A --no-lock supabase/tests/functions_test.ts
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { exportJWK, exportPKCS8, generateKeyPair, SignJWT } from "npm:jose@6.3.1";
import nodemailer from "npm:nodemailer@10.6.11";
import { digest } from "../functions/_shared/digest.ts";
import { readSubscription } from "../functions/_shared/play_state.ts";
import { occursOn } from "../functions/_shared/recurrence.ts";

const here = new URL(".", import.meta.url).pathname;
const run = async (cmd: string, args: string[], input = "") => {
  const p = new Deno.Command(cmd, { args, stdin: "piped", stdout: "piped", stderr: "piped" }).spawn();
  const w = p.stdin.getWriter();
  await w.write(new TextEncoder().encode(input));
  await w.close();
  const { code, stdout, stderr } = await p.output();
  if (code !== 0) throw new Error(new TextDecoder().decode(stderr));
  return new TextDecoder().decode(stdout).trim();
};

// Stands in for Gmail.
// deno-lint-ignore no-explicit-any
const sender = { send: (_: any) => {} };
// deno-lint-ignore no-explicit-any
(nodemailer as any).createTransport = (o: any) => {
  assert.deepEqual([o.host, o.port, o.secure], ["smtp.gmail.com", 465, true]);
  // deno-lint-ignore no-explicit-any
  return { sendMail: async (m: any) => await sender.send(m), close() {} };
};

const base = "https://project.test";
const push = "push@project.iam.gserviceaccount.com";
const google = new Map<string, Record<string, unknown> | number>();
const acknowledged: string[] = [];
let dir = "", removed: string[] = [];
const sql = (q: string, role = "postgres") =>
  run("psql", ["-X", "-q", "-A", "-t", "-v", "ON_ERROR_STOP=1", "-h", dir, "-U", "postgres", "-d", "postgres", "-f", "-"],
    role === "postgres" ? q : `set role ${role};\n${q}`);
const lit = (v: unknown) =>
  v === null || v === undefined ? "null" : typeof v === "boolean" || typeof v === "number" ? `${v}` : `'${String(v).replaceAll("'", "''")}'`;

const signing = await generateKeyPair("RS256", { extractable: true });
const stranger = await generateKeyPair("RS256", { extractable: true });
const jwk = { ...(await exportJWK(signing.publicKey)), kid: "k1", alg: "RS256", use: "sig" };
const reply = (status: number, b: unknown) => new Response(JSON.stringify(b), { status, headers: { "content-type": "application/json" } });

async function world(input: Request | URL | string, init?: RequestInit): Promise<Response> {
  const r = new Request(input, init), u = new URL(r.url);
  if (u.origin === base && u.pathname === "/auth/v1/user") {
    // Tokens in this test are the person's id.
    const id = r.headers.get("authorization")?.replace("Bearer ", "") ?? "";
    const found = /^[0-9a-f-]{36}$/.test(id) && await sql(`select id from auth.users where id = '${id}'`);
    return found ? reply(200, { id, aud: "authenticated" }) : reply(403, { code: 403, msg: "bad jwt" });
  }
  if (u.origin === base && u.pathname === "/auth/v1/logout") return new Response(null, { status: 204 });
  if (u.origin === base && u.pathname.startsWith("/auth/v1/admin/users/")) {
    await sql(`delete from auth.users where id = '${u.pathname.split("/").at(-1)}'`);
    return reply(200, {});
  }
  if (u.origin === base && u.pathname.startsWith("/rest/v1/rpc/")) {
    assert.equal(r.headers.get("apikey"), "sb_secret_test");
    const name = u.pathname.split("/").at(-1)!, args = Object.entries(await r.json());
    const call = `public.${name}(${args.map(([k, v]) => `${k} => ${lit(v)}`).join(", ")})`;
    const kind = await sql(`select proretset::text || (prorettype = 'text'::regtype)::text from pg_proc where proname = ${lit(name)}`);
    try {
      const out = await sql(
        kind === "truefalse" ? `select coalesce(json_agg(t), '[]') from ${call} t`
          : kind === "truetrue" ? `select coalesce(json_agg(t), '[]') from ${call} t(name)`.replace("json_agg(t)", "json_agg(t.name)")
          : `select to_json(${call})`, "service_role");
      return out === "" ? new Response(null, { status: 204 }) : reply(200, JSON.parse(out));
    } catch (e) {
      const m = String(e);
      return reply(409, { code: m.includes("foreign key") ? "23503" : "XX000", message: m });
    }
  }
  if (u.origin === base && u.pathname === "/storage/v1/object/media" && r.method === "DELETE") {
    const { prefixes } = await r.json();
    removed.push(...prefixes);
    await sql(`delete from storage.objects where name in (${prefixes.map(lit).join(",")})`);
    return reply(200, prefixes.map((name: string) => ({ name })));
  }
  if (u.href === "https://oauth2.googleapis.com/token") return reply(200, { access_token: "g", expires_in: 3600 });
  if (u.href === "https://www.googleapis.com/oauth2/v3/certs") return reply(200, { keys: [jwk] });
  if (u.hostname === "androidpublisher.googleapis.com") {
    assert.equal(r.headers.get("authorization"), "Bearer g");
    const ack = u.pathname.match(/subscriptions\/(\w+)\/tokens\/([^:]+):acknowledge$/);
    if (ack) {
      acknowledged.push(ack[2]);
      return new Response(null, { status: 204 });
    }
    const s = google.get(u.pathname.split("/").at(-1)!) ?? 404;
    return typeof s === "number" ? reply(s, {}) : reply(200, s);
  }
  throw new Error(`unexpected request: ${r.method} ${r.url}`);
}

// ------------------------------------------------------------------ setting

const handlers: Record<string, (r: Request) => Promise<Response>> = {};
const serve = Deno.serve, realFetch = globalThis.fetch;
async function start() {
  dir = await run("sh", [`${here}server.sh`, "start"]);
  globalThis.fetch = world as typeof fetch;
  Deno.env.set("SUPABASE_URL", base);
  Deno.env.set("SUPABASE_SECRET_KEYS", JSON.stringify({ default: "sb_secret_test" }));
  Deno.env.set("PLAY_PUSH_ACCOUNT", push);
  Deno.env.delete("SMTP_USER");
  for (const f of ["verify-purchase", "play-notifications", "jobs", "delete-account"]) {
    // deno-lint-ignore no-explicit-any
    (Deno as any).serve = (h: any) => (handlers[f] = h);
    await import(`../functions/${f}/index.ts`);
  }
  // deno-lint-ignore no-explicit-any
  (Deno as any).serve = serve;
}
async function stop() {
  globalThis.fetch = realFetch;
  await run("sh", [`${here}server.sh`, "stop", dir]);
}

const call = async (f: string, b: unknown, headers: Record<string, string> = {}) => {
  const r = await handlers[f](new Request(`${base}/functions/v1/${f}`, { method: "POST", body: JSON.stringify(b), headers }));
  return [r.status, await r.json()] as [number, Record<string, unknown>];
};
const as = (user: string) => ({ authorization: `Bearer ${user}` });
const person = async () => {
  const id = crypto.randomUUID();
  await sql(`insert into auth.users (id, email, email_confirmed_at) values ('${id}', '${id}@example.com', now())`);
  return id;
};
const plan = (user: string) => sql(`select (private.plan_of('${user}')).id`);
const days = (n: number) => new Date(Date.now() + n * 86_400_000).toISOString();
const subscription = (user: string | null, more: Record<string, unknown> = {}, line: Record<string, unknown> = {}) => ({
  subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
  startTime: days(-1),
  acknowledgementState: "ACKNOWLEDGEMENT_STATE_PENDING",
  ...(user ? { externalAccountIdentifiers: { obfuscatedExternalAccountId: user } } : {}),
  lineItems: [{ productId: "nauta_smart", expiryTime: days(29), autoRenewingPlan: { autoRenewEnabled: true }, latestSuccessfulOrderId: "GPA.1",
    offerDetails: { basePlanId: "monthly" }, ...line }],
  ...more,
});
const signed = async (over: { key?: CryptoKey; aud?: string; email?: string } = {}) => ({
  authorization: `Bearer ${await new SignJWT({ email: over.email ?? push, email_verified: true })
    .setProtectedHeader({ alg: "RS256", kid: "k1" }).setIssuer("https://accounts.google.com")
    .setAudience(over.aud ?? `${base}/functions/v1/play-notifications`).setIssuedAt().setExpirationTime("5m")
    .sign(over.key ?? signing.privateKey)}`,
});
const message = (token: string) => ({
  message: {
    data: btoa(JSON.stringify({ packageName: "com.codejoint.noteit", subscriptionNotification: { notificationType: 2, purchaseToken: token } })),
  },
});

Deno.test({ name: "functions", sanitizeOps: false, sanitizeResources: false }, async (t) => {
  await start();
  try {
    await t.step("purchases can't be checked before the store's key is there", async () => {
      const [status, answer] = await call("verify-purchase", { platform: "android", token: "a" }, as(await person()));
      assert.deepEqual([status, answer], [503, { error: "not_set_up" }]);
    });
    Deno.env.set("GOOGLE_SERVICE_ACCOUNT", JSON.stringify({ client_email: "x@y", private_key: await exportPKCS8(signing.privateKey) }));

    await t.step("strangers get nowhere", async () => {
      assert.equal((await call("verify-purchase", { platform: "android", token: "a" }))[0], 401);
      assert.equal((await call("verify-purchase", {}, as("nonsense")))[0], 401);
      assert.equal((await call("delete-account", {}))[0], 401);
      assert.equal((await call("jobs", { job: "media" }))[0], 401);
      assert.equal((await call("jobs", { job: "media" }, { "x-jobs-secret": "0".repeat(64) }))[0], 401);
    });

    await t.step("a purchase turns the plan on and is confirmed to Google", async () => {
      const u = await person();
      google.set("buy", subscription(u));
      const [status, answer] = await call("verify-purchase", { platform: "android", token: "buy" }, as(u));
      assert.equal(status, 200);
      assert.equal(answer.plan, "smart");
      assert.equal(await plan(u), "smart");
      assert.deepEqual(acknowledged, ["buy"]);
    });

    await t.step("nobody can use someone else's purchase", async () => {
      const u = await person(), thief = await person();
      google.set("mine", subscription(u));
      assert.equal((await call("verify-purchase", { platform: "android", token: "mine" }, as(thief)))[0], 409);
      // Without a name on it, it belongs to whoever showed it first.
      google.set("unnamed", subscription(null));
      assert.equal((await call("verify-purchase", { platform: "android", token: "unnamed" }, as(u)))[0], 200);
      assert.equal((await call("verify-purchase", { platform: "android", token: "unnamed" }, as(thief)))[0], 409);
      assert.equal(await plan(thief), "basic");
    });

    await t.step("invented, unpaid and unknown purchases give nothing", async () => {
      const u = await person();
      assert.equal((await call("verify-purchase", { platform: "android", token: "invented" }, as(u)))[0], 402);
      google.set("cash", subscription(u, { subscriptionState: "SUBSCRIPTION_STATE_PENDING" }));
      await call("verify-purchase", { platform: "android", token: "cash" }, as(u));
      google.set("odd", subscription(u, {}, { productId: "something_else" }));
      assert.equal((await call("verify-purchase", { platform: "android", token: "odd" }, as(u)))[0], 402);
      google.set("new", subscription(u, { subscriptionState: "SUBSCRIPTION_STATE_INVENTED_LATER" }));
      assert.equal((await call("verify-purchase", { platform: "android", token: "new" }, as(u)))[0], 402);
      assert.equal((await call("verify-purchase", { platform: "android", token: 5 }, as(u)))[0], 400);
      assert.equal((await call("verify-purchase", { platform: "windows", token: "x" }, as(u)))[0], 400);
      assert.equal(await plan(u), "basic");
      assert.ok(!acknowledged.includes("cash"));
    });

    await t.step("when Google is down nothing changes", async () => {
      const u = await person();
      google.set("steady", subscription(u));
      await call("verify-purchase", { platform: "android", token: "steady" }, as(u));
      google.set("steady", 500);
      assert.equal((await call("verify-purchase", {}, as(u)))[0], 502);
      assert.equal(await plan(u), "smart");
    });

    await t.step("an upgrade replaces the plan before it", async () => {
      const u = await person();
      google.set("small", subscription(u));
      await call("verify-purchase", { platform: "android", token: "small" }, as(u));
      google.set("big", subscription(u, { linkedPurchaseToken: "small" }, { productId: "nauta_genius" }));
      await call("verify-purchase", { platform: "android", token: "big" }, as(u));
      assert.equal(await plan(u), "genius");
      assert.equal(await sql(`select string_agg(status, ',' order by status) from public.entitlements where user_id = '${u}'`), "active,replaced");
    });

    const kept = (u: string, what: string) =>
      sql(`select ${what} from public.entitlements e join private.store_purchases s on s.entitlement_id = e.id where e.user_id = '${u}' and e.status = 'active'`);

    await t.step("each of the four things on sale gives its plan", async () => {
      for (const [product, base, name, period] of [
        ["nauta_smart", "monthly", "smart", "month"], ["nauta_smart", "yearly", "smart", "year"],
        ["nauta_genius", "monthly", "genius", "month"], ["nauta_genius", "yearly", "genius", "year"],
      ]) {
        const u = await person(), token = `sale-${name}-${period}`;
        google.set(token, subscription(u, {}, { productId: product, offerDetails: { basePlanId: base }, expiryTime: days(period === "year" ? 364 : 29) }));
        const [status, answer] = await call("verify-purchase", { platform: "android", token }, as(u));
        assert.deepEqual([status, answer.plan, answer.period], [200, name, period]);
        assert.equal(await plan(u), name);
        // The same room, however it is paid.
        assert.equal(await sql(`select (private.plan_of('${u}')).media_bytes = (select media_bytes from public.plans where id = '${name}')`), "t");
      }
      const u = await person();
      google.set("weekly", subscription(u, {}, { offerDetails: { basePlanId: "weekly" } }));
      assert.equal((await call("verify-purchase", { platform: "android", token: "weekly" }, as(u)))[0], 402);
      assert.equal(await plan(u), "basic");
      assert.ok(!acknowledged.includes("weekly"), "Google gives the money back for what we don't sell");
    });

    await t.step("a promo code is a purchase like any other, free for now", async () => {
      const u = await person();
      const trial = { offerPhase: { freeTrial: {} }, signupPromotion: { vanityCode: { promotionCode: "WELCOME2027" } } };
      google.set("coded", subscription(u, {}, trial));
      assert.equal((await call("verify-purchase", { platform: "android", token: "coded" }, as(u)))[0], 200);
      assert.equal(await kept(u, "concat_ws(' ', e.plan, e.source, e.trial, e.auto_renews, s.promo_code)"), "smart google_play t t WELCOME2027");
      assert.ok(acknowledged.includes("coded"));
      // The free time is over and it was paid for: the code stays on record.
      google.set("coded", subscription(u, {}, { offerPhase: { basePrice: {} }, expiryTime: days(59) }));
      await call("play-notifications", message("coded"), await signed());
      assert.equal(await kept(u, "concat_ws(' ', e.trial, s.promo_code)"), "f WELCOME2027");
      // Or it was cancelled during the free time.
      google.set("coded", subscription(u, { subscriptionState: "SUBSCRIPTION_STATE_EXPIRED" }, { expiryTime: days(-1) }));
      await call("play-notifications", message("coded"), await signed());
      assert.equal(await plan(u), "basic");

      // Redeemed in the Play Store, outside the app: nobody's name is on it.
      const v = await person();
      google.set("gift", subscription(null, {}, { offerPhase: { freeTrial: {} }, signupPromotion: { oneTimeCode: {} } }));
      assert.equal((await call("verify-purchase", { platform: "android", token: "gift" }, as(v)))[0], 200);
      assert.equal(await kept(v, "s.promo_code"), "one-time");
    });

    await t.step("a smaller plan waits until the bigger one is used up", async () => {
      const u = await person();
      google.set("year", subscription(u, {}, { productId: "nauta_genius", offerDetails: { basePlanId: "yearly" }, expiryTime: days(200) }));
      await call("verify-purchase", { platform: "android", token: "year" }, as(u));
      const waiting = { productId: "nauta_smart", offerDetails: { basePlanId: "monthly" }, autoRenewingPlan: { autoRenewEnabled: true } };
      const before = subscription(u, { linkedPurchaseToken: "year" });
      before.lineItems = [waiting, { ...before.lineItems[0], productId: "nauta_genius", offerDetails: { basePlanId: "yearly" }, expiryTime: days(200),
        autoRenewingPlan: { autoRenewEnabled: false }, deferredItemReplacement: { productId: "nauta_smart" } }] as never;
      google.set("later", before);
      await call("verify-purchase", { platform: "android", token: "later" }, as(u));
      // Google says the first purchase is over; that must not end the plan.
      google.set("year", subscription(u, { subscriptionState: "SUBSCRIPTION_STATE_EXPIRED" }, { productId: "nauta_genius", offerDetails: { basePlanId: "yearly" }, expiryTime: days(-1) }));
      await call("play-notifications", message("year"), await signed());
      assert.equal(await plan(u), "genius");
      assert.equal(await kept(u, "concat_ws(' ', e.period, e.auto_renews, e.next_plan)"), "year t smart");
      google.set("later", subscription(u, { linkedPurchaseToken: "year" }));
      await call("play-notifications", message("later"), await signed());
      assert.equal(await plan(u), "smart");
      assert.equal(await kept(u, "concat_ws(' ', e.period, coalesce(e.next_plan, '-'))"), "month -");
    });

    await t.step("only Google can report changes", async () => {
      const m = message("steady");
      assert.equal((await call("play-notifications", m))[0], 401);
      assert.equal((await call("play-notifications", m, await signed({ key: stranger.privateKey })))[0], 401);
      assert.equal((await call("play-notifications", m, await signed({ aud: "https://elsewhere.test" })))[0], 401);
      assert.equal((await call("play-notifications", m, await signed({ email: "other@project.iam.gserviceaccount.com" })))[0], 401);
    });

    await t.step("renewal, failed payment, cancellation and refund arrive by themselves", async () => {
      const u = await person();
      google.set("life", subscription(u));
      const tell = async () => assert.equal((await call("play-notifications", message("life"), await signed()))[0], 200);
      await tell(); // even before the app had a chance to say anything
      assert.equal(await plan(u), "smart");
      assert.ok(acknowledged.includes("life"));
      for (const [state, expiry, expected] of [
        ["IN_GRACE_PERIOD", 3, "smart"], ["ON_HOLD", -1, "basic"], ["ACTIVE", 30, "smart"], ["PAUSED", 30, "basic"],
        ["CANCELED", 10, "smart"], ["CANCELED", -1, "basic"], ["ACTIVE", 30, "smart"], ["EXPIRED", -1, "basic"],
      ] as const) {
        google.set("life", subscription(u, { subscriptionState: `SUBSCRIPTION_STATE_${state}` }, {
          expiryTime: days(expiry), autoRenewingPlan: { autoRenewEnabled: !["CANCELED", "EXPIRED"].includes(state) },
        }));
        await tell();
        assert.equal(await plan(u), expected, `${state} ${expiry}`);
      }
    });

    await t.step("messages that aren't about a purchase are accepted and ignored", async () => {
      const send = async (data: string) => (await call("play-notifications", { message: { data } }, await signed()))[0];
      assert.equal(await send(btoa(JSON.stringify({ packageName: "com.codejoint.noteit", testNotification: { version: "1.0" } }))), 200);
      assert.equal(await send("%%%"), 200);
      google.set("ghost", subscription(crypto.randomUUID()));
      assert.equal((await call("play-notifications", message("ghost"), await signed()))[0], 200);
      google.set("life", 500);
      assert.equal((await call("play-notifications", message("life"), await signed()))[0], 503);
    });

    const scheduler = { "x-jobs-secret": await sql("select secret from vault.secrets where name = 'jobs_secret'") };
    await t.step("the scheduler looks after what messages missed", async () => {
      const u = await person();
      google.set("missed", subscription(u, {}, { expiryTime: days(0.01) }));
      await call("verify-purchase", { platform: "android", token: "missed" }, as(u));
      await sql("update private.store_purchases set checked_at = now() - interval '1 day' where token = 'missed'");
      google.set("missed", subscription(u, { subscriptionState: "SUBSCRIPTION_STATE_EXPIRED" }, { expiryTime: days(-0.01), autoRenewingPlan: {} }));
      const [status, answer] = await call("jobs", { job: "purchases" }, scheduler);
      assert.deepEqual([status, answer], [200, { checked: 1 }]);
      assert.equal(await plan(u), "basic");
      assert.deepEqual(await call("jobs", { job: "digests" }, scheduler), [200, { skipped: "email is not set up" }]);
      assert.equal((await call("jobs", { job: "constructor" }, scheduler))[0], 400);
    });

    await t.step("a dead address doesn't keep the others from their email", async () => {
      const [dead, fine, off] = [await person(), await person(), await person()];
      for (const u of [dead, fine, off]) {
        await sql(`insert into public.profiles (user_id, email_daily, daily_minute) values ('${u}', ${u !== off}, 0);
          insert into public.tasks (id, user_id, title, due_date, created_at, updated_at)
          values (gen_random_uuid(), '${u}', 'Water the plants', (now() at time zone 'UTC')::date, now(), now())`);
      }
      await sql(`update auth.users set email = 'dead@example.com' where id = '${dead}'`);
      const mail: { to: string; text: string }[] = [];
      let up = true;
      sender.send = (m) => {
        if (!up) throw Object.assign(new Error("connection lost"), { code: "ECONNECTION" });
        if (m.to.address === "dead@example.com") throw Object.assign(new Error("550 no such user"), { code: "EENVELOPE", responseCode: 550 });
        mail.push({ to: m.to.address, text: m.text });
      };
      Deno.env.set("SMTP_USER", "sender@example.com");
      Deno.env.set("SMTP_PASSWORD", "x");
      up = false;
      assert.equal((await call("jobs", { job: "digests" }, scheduler))[0], 500);
      up = true;
      assert.deepEqual(await call("jobs", { job: "digests" }, scheduler), [200, { sent: 1 }]);
      assert.deepEqual(mail.map((m) => m.to), [`${fine}@example.com`]);
      assert.match(mail[0].text, /Water the plants/);
      // Once a day.
      assert.deepEqual(await call("jobs", { job: "digests" }, scheduler), [200, { sent: 0 }]);
    });

    await t.step("files nobody refers to are cleared away", async () => {
      await sql("insert into storage.objects (bucket_id, name, created_at) values ('media', 'x/old', now() - interval '9 days'), ('media', 'x/new', now())");
      removed = [];
      assert.deepEqual(await call("jobs", { job: "media" }, scheduler), [200, { removed: 1 }]);
      assert.deepEqual(removed, ["x/old"]);
    });

    await t.step("deleting an account takes its files and nothing else", async () => {
      const u = await person(), other = await person();
      await sql(`insert into storage.objects (bucket_id, name) select 'media', '${u}/' || n from generate_series(1, 1200) n`);
      await sql(`insert into storage.objects (bucket_id, name) values ('media', '${other}/keep')`);
      assert.deepEqual(await call("delete-account", {}, as(u)), [200, { ok: true }]);
      assert.equal(await sql(`select count(*) from auth.users where id = '${u}'`), "0");
      assert.equal(await sql(`select string_agg(name, ',') from storage.objects where name like '%/keep' or name like '${u}/%'`), `${other}/keep`);
      assert.equal((await call("delete-account", {}, as(u)))[0], 401);
    });
  } finally {
    await stop();
  }
});

Deno.test("repeating tasks fall on the same days as in the app", () => {
  const cases = JSON.parse(readFileSync(`${here}recurrence_cases.json`, "utf8")) as [unknown, string, boolean][];
  assert.ok(cases.length > 1000);
  for (const [rule, day, expected] of cases) {
    assert.equal(occursOn(rule, day), expected, JSON.stringify([rule, day]));
    assert.equal(occursOn(JSON.stringify(rule), day), expected);
  }
  for (const bad of [null, "", "{", 5, { freq: "hourly", start: "2026-01-01" }, { freq: "daily", start: "2026-02-31" }]) {
    assert.equal(occursOn(bad, "2026-03-01"), false);
  }
});

const task = (title: string, due: string, more = {}) => ({ title, due, minute: null, kind: 0, recurrence: null, done: false, ...more });
const morning = {
  user_id: "", email: "", display_name: "Mona", locale: "en", today: "2026-12-27", wants_daily: true, wants_overdue: true,
  tasks: [
    task("Late <b>&", "2026-12-20"), task("Now", "2026-12-27", { minute: 1020 }), task("Party", "2026-12-01", { kind: 1 }),
    task("Gym", "2026-12-01", { recurrence: { freq: "daily", start: "2026-12-01" } }),
    task("Done gym", "2026-12-01", { recurrence: { freq: "daily", start: "2026-12-01" }, done: true }),
    task("Mondays", "2026-12-07", { recurrence: { freq: "weekly", start: "2026-12-07" } }),
  ],
};
Deno.test("the morning email says what is due, and only that", () => {
  const m = digest(morning)!;
  assert.equal(m.subject, "2 things for today");
  assert.match(m.html, /Late &lt;b&gt;&amp;/);
  assert.match(m.text, /Today\n- Now\n- Gym\n\nOverdue\n- Late/);
  assert.match(m.html, /5:00.PM/);
  for (const no of ["Party", "Done gym", "Mondays"]) assert.ok(!m.html.includes(no), no);
  assert.equal(digest({ ...morning, wants_daily: false })!.subject, "1 task is overdue");
  assert.equal(digest({ ...morning, tasks: [] }), null);
  const ar = digest({ ...morning, locale: "ar" })!;
  assert.equal(ar.subject, "شيئان اليوم");
  assert.match(ar.html, /<html lang="ar" dir="rtl">/);
});

Deno.test("a state Google adds later gives nothing away", () => {
  assert.equal(readSubscription({ subscriptionState: "X", lineItems: [{ productId: "nauta_smart" }] }), null);
  assert.equal(readSubscription({}), null);
  assert.equal(readSubscription(null), null);
});
