// Verifies a Media Sync purchase with the store and grants the entitlement.
//
// The client is never trusted: the purchase token / signed transaction is
// validated server-side with Google Play Developer API or App Store Server
// API, then `public.entitlements` is written with the service role.
//
// Required secrets (supabase secrets set …):
//   MEDIA_SYNC_PRODUCT_ID            store product id (same on both stores)
//   ANDROID_PACKAGE_NAME             com.yousefsayed.noteit
//   GOOGLE_SERVICE_ACCOUNT_JSON      service account with Play Console access
//   APPLE_BUNDLE_ID                  com.yousefsayed.noteit
//   APPLE_ISSUER_ID / APPLE_KEY_ID / APPLE_PRIVATE_KEY   App Store Connect API key
//   APPLE_ENVIRONMENT                "Production" | "Sandbox"
import { createClient } from "jsr:@supabase/supabase-js@2";
import { decodeJwt, importPKCS8, SignJWT } from "npm:jose@5";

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

  let body: { platform?: string; productId?: string; verificationData?: string };
  try {
    body = await req.json();
  } catch {
    return json(400, { error: "bad_request" });
  }
  const productId = Deno.env.get("MEDIA_SYNC_PRODUCT_ID");
  if (!productId) return json(503, { error: "not_configured" });
  if (body.productId !== productId || typeof body.verificationData !== "string" || body.verificationData.length > 20000) {
    return json(400, { error: "bad_request" });
  }

  let transactionId: string | null = null;
  try {
    if (body.platform === "android") {
      transactionId = await verifyGoogle(productId, body.verificationData, user.id);
    } else if (body.platform === "ios") {
      transactionId = await verifyApple(productId, body.verificationData, user.id);
    } else {
      return json(400, { error: "bad_platform" });
    }
  } catch (e) {
    console.error("verification error", (e as Error).message);
    return json(502, { error: "store_unavailable" });
  }
  if (!transactionId) return json(402, { error: "not_purchased" });

  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  // A store transaction can only ever unlock one account.
  const { data: existing } = await admin.from("entitlements")
    .select("user_id").eq("platform", body.platform).eq("store_transaction_id", transactionId).maybeSingle();
  if (existing && existing.user_id !== user.id) return json(409, { error: "owned_by_other_account" });

  const { error } = await admin.from("entitlements").upsert({
    user_id: user.id,
    product: "media_sync",
    active: true,
    platform: body.platform,
    store_transaction_id: transactionId,
    verified_at: new Date().toISOString(),
  });
  if (error) return json(500, { error: "db_error" });
  return json(200, { ok: true });
});

async function googleAccessToken(): Promise<string> {
  const sa = JSON.parse(Deno.env.get("GOOGLE_SERVICE_ACCOUNT_JSON")!);
  const key = await importPKCS8(sa.private_key, "RS256");
  const now = Math.floor(Date.now() / 1000);
  const assertion = await new SignJWT({ scope: "https://www.googleapis.com/auth/androidpublisher" })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(sa.client_email).setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt(now).setExpirationTime(now + 600).sign(key);
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  if (!r.ok) throw new Error(`google token ${r.status}`);
  return (await r.json()).access_token;
}

/** Returns the order id when the purchase is valid, purchased and bound to this user. */
async function verifyGoogle(productId: string, purchaseToken: string, userId: string): Promise<string | null> {
  const pkg = Deno.env.get("ANDROID_PACKAGE_NAME")!;
  const token = await googleAccessToken();
  const r = await fetch(
    `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(pkg)}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}`,
    { headers: { Authorization: `Bearer ${token}` } },
  );
  if (r.status === 404 || r.status === 400) return null;
  if (!r.ok) throw new Error(`google verify ${r.status}`);
  const p = await r.json();
  // purchaseState 0 = purchased; obfuscatedExternalAccountId binds it to the account.
  if (p.purchaseState !== 0) return null;
  if (p.obfuscatedExternalAccountId && p.obfuscatedExternalAccountId !== userId) return null;
  if (p.acknowledgementState === 0) {
    await fetch(
      `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(pkg)}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}:acknowledge`,
      { method: "POST", headers: { Authorization: `Bearer ${token}` } },
    );
  }
  return p.orderId ?? null;
}

/** Looks the transaction up with the App Store Server API (authoritative). */
async function verifyApple(productId: string, signedOrReceipt: string, userId: string): Promise<string | null> {
  // StoreKit 2 clients send a JWS transaction; read its id, then ask Apple.
  let transactionId: string;
  try {
    transactionId = String(decodeJwt(signedOrReceipt).transactionId ?? "");
  } catch {
    return null;
  }
  if (!transactionId) return null;
  const key = await importPKCS8(Deno.env.get("APPLE_PRIVATE_KEY")!.replace(/\\n/g, "\n"), "ES256");
  const now = Math.floor(Date.now() / 1000);
  const jwt = await new SignJWT({ bid: Deno.env.get("APPLE_BUNDLE_ID")! })
    .setProtectedHeader({ alg: "ES256", kid: Deno.env.get("APPLE_KEY_ID")!, typ: "JWT" })
    .setIssuer(Deno.env.get("APPLE_ISSUER_ID")!).setAudience("appstoreconnect-v1")
    .setIssuedAt(now).setExpirationTime(now + 600).sign(key);
  const host = Deno.env.get("APPLE_ENVIRONMENT") === "Sandbox"
    ? "https://api.storekit-sandbox.itunes.apple.com"
    : "https://api.storekit.itunes.apple.com";
  const r = await fetch(`${host}/inApps/v1/transactions/${encodeURIComponent(transactionId)}`, {
    headers: { Authorization: `Bearer ${jwt}` },
  });
  if (r.status === 404) return null;
  if (!r.ok) throw new Error(`apple verify ${r.status}`);
  const { signedTransactionInfo } = await r.json();
  // Response comes from Apple over TLS with our API key; payload fields:
  const tx = decodeJwt(signedTransactionInfo) as Record<string, unknown>;
  if (tx.productId !== productId || tx.bundleId !== Deno.env.get("APPLE_BUNDLE_ID")) return null;
  if (tx.revocationDate) return null;
  if (tx.appAccountToken && String(tx.appAccountToken).toLowerCase() !== userId.toLowerCase()) return null;
  return String(tx.originalTransactionId ?? tx.transactionId);
}
