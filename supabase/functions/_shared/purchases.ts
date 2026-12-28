// Asks the stores about purchases and writes down what they say.
//
// Secrets, entered in the Supabase dashboard:
//   GOOGLE_SERVICE_ACCOUNT   JSON key of a service account that may see
//                            subscriptions in the Play Console
//   APPLE_ISSUER_ID, APPLE_KEY_ID, APPLE_PRIVATE_KEY, APPLE_ENVIRONMENT
//                            only once the app is sold on the App Store
import { decodeJwt, importPKCS8, SignJWT } from "npm:jose@6.3.1";
import { readSubscription, type Status, type Subscription } from "./play_state.ts";
import { rpc } from "./server.ts";

export const PACKAGE = "com.codejoint.noteit";
const api = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${PACKAGE}/purchases`;

export class NotSetUp extends Error {}

export type Outcome = { ok: true; plan: string; status: Status } | { error: string };

let access: { token: string; until: number } | undefined;

async function googleToken(): Promise<string> {
  if (access && access.until > Date.now()) return access.token;
  const raw = Deno.env.get("GOOGLE_SERVICE_ACCOUNT");
  if (!raw) throw new NotSetUp("GOOGLE_SERVICE_ACCOUNT");
  const account = JSON.parse(raw);
  const assertion = await new SignJWT({ scope: "https://www.googleapis.com/auth/androidpublisher" })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(account.client_email).setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt().setExpirationTime("10m")
    .sign(await importPKCS8(account.private_key, "RS256"));
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  if (!r.ok) throw new Error(`google sign-in ${r.status}`);
  const t = await r.json();
  access = { token: t.access_token, until: Date.now() + (t.expires_in - 120) * 1000 };
  return access.token;
}

const google = async (path: string, init: RequestInit = {}) =>
  await fetch(`${api}/${path}`, { ...init, headers: { authorization: `Bearer ${await googleToken()}` } });

const apply = (source: string, token: string, user: string | null, s: Subscription) =>
  rpc<Outcome>("srv_apply_purchase", {
    p_source: source, p_token: token, p_user: user, p_product: s.product, p_status: s.status,
    p_auto_renews: s.autoRenews, p_starts_at: s.startsAt, p_expires_at: s.expiresAt,
    p_linked_token: s.linkedToken, p_offer_id: s.offerId, p_order_id: s.orderId, p_is_test: s.isTest,
    p_base_plan: s.basePlan, p_trial: s.trial, p_promo_code: s.promoCode, p_next_product: s.nextProduct,
  });

/**
 * Looks a Google Play subscription up and records its state. [user] is the
 * account that showed it, when one did: a purchase made for another account
 * is refused.
 */
export async function checkGoogle(token: string, user: string | null): Promise<Outcome> {
  const r = await google(`subscriptionsv2/tokens/${encodeURIComponent(token)}`);
  if (r.status === 410) {
    // Over for so long that Google has forgotten it.
    await rpc("srv_void_purchase", { p_token: token });
    return { error: "not_found" };
  }
  if (r.status === 400 || r.status === 404) return { error: "not_found" };
  if (!r.ok) throw new Error(`google play ${r.status}`);
  const s = readSubscription(await r.json());
  if (!s) return { error: "not_found" };
  if (user && s.account && s.account !== user) return { error: "other_account" };

  const outcome = await apply("google_play", token, user ?? s.account, s);
  if ("ok" in outcome && s.needsAcknowledgement) {
    // Without this Google gives the money back after three days.
    const a = await google(
      `subscriptions/${encodeURIComponent(s.product)}/tokens/${encodeURIComponent(token)}:acknowledge`,
      { method: "POST" },
    );
    if (!a.ok) throw new Error(`acknowledge ${a.status}`);
  }
  return outcome;
}

/**
 * The same for the App Store. Ready but not in use: it answers "not set up"
 * until the keys of an Apple developer account are there. [proof] is either
 * the signed transaction from the phone or the id kept from an earlier check.
 */
export async function checkApple(proof: string, user: string | null): Promise<Outcome> {
  const [issuer, kid, pem] = ["APPLE_ISSUER_ID", "APPLE_KEY_ID", "APPLE_PRIVATE_KEY"].map((k) => Deno.env.get(k));
  if (!issuer || !kid || !pem) throw new NotSetUp("APPLE_*");
  let id = proof;
  if (!/^\d+$/.test(id)) {
    try {
      id = String(decodeJwt(proof).originalTransactionId ?? "");
    } catch {
      id = "";
    }
  }
  if (!/^\d+$/.test(id)) return { error: "not_found" };
  const jwt = await new SignJWT({ bid: PACKAGE })
    .setProtectedHeader({ alg: "ES256", kid, typ: "JWT" })
    .setIssuer(issuer).setAudience("appstoreconnect-v1").setIssuedAt().setExpirationTime("10m")
    .sign(await importPKCS8(pem.replace(/\\n/g, "\n"), "ES256"));
  const host = Deno.env.get("APPLE_ENVIRONMENT") === "Sandbox" ? "api.storekit-sandbox" : "api.storekit";
  const r = await fetch(`https://${host}.itunes.apple.com/inApps/v1/subscriptions/${id}`, {
    headers: { authorization: `Bearer ${jwt}` },
  });
  if (r.status === 404) return { error: "not_found" };
  if (!r.ok) throw new Error(`app store ${r.status}`);
  const answer = await r.json();
  if (answer.bundleId !== PACKAGE) return { error: "not_found" };
  // deno-lint-ignore no-explicit-any
  const last = (answer.data ?? []).flatMap((g: any) => g.lastTransactions ?? []).find((t: any) =>
    t.originalTransactionId === id
  );
  const status = ({ 1: "active", 2: "expired", 3: "on_hold", 4: "grace", 5: "expired" } as Record<number, Status>)[
    last?.status
  ];
  if (!status) return { error: "not_found" };
  // Both came straight from Apple over TLS, in answer to our own request.
  const t = decodeJwt(last.signedTransactionInfo) as Record<string, unknown>;
  const renewal = decodeJwt(last.signedRenewalInfo) as Record<string, unknown>;
  const account = typeof t.appAccountToken === "string" ? t.appAccountToken.toLowerCase() : null;
  if (user && account && account !== user) return { error: "other_account" };
  const at = (ms: unknown) => new Date(Number(ms)).toISOString();
  return await apply("app_store", id, user ?? account, {
    product: String(t.productId),
    basePlan: null,
    trial: t.offerDiscountType === "FREE_TRIAL",
    promoCode: null,
    nextProduct: null,
    status: status === "active" && renewal.autoRenewStatus !== 1 ? "canceled" : status,
    autoRenews: renewal.autoRenewStatus === 1,
    startsAt: at(t.originalPurchaseDate),
    expiresAt: at(status === "grace" ? renewal.gracePeriodExpiresDate : t.expiresDate),
    linkedToken: null,
    offerId: null,
    orderId: String(t.transactionId),
    isTest: t.environment === "Sandbox",
    account,
    needsAcknowledgement: false,
  });
}

export const check = (source: string, token: string, user: string | null) =>
  source === "google_play" ? checkGoogle(token, user) : checkApple(token, user);
