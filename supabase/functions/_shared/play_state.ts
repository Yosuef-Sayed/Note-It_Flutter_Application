// How Google Play's description of a subscription reads in our database.
// Nothing here talks to anyone, so it can be tested anywhere.

export type Status = "pending" | "active" | "grace" | "canceled" | "on_hold" | "paused" | "expired";

export interface Subscription {
  product: string;
  /** monthly or yearly on Google Play; the App Store has a product for each. */
  basePlan: string | null;
  status: Status;
  autoRenews: boolean;
  /** Free for now, because of a promo code or an offer. */
  trial: boolean;
  /** The promo code it started with. Google keeps single-use ones to itself. */
  promoCode: string | null;
  /** What was chosen to follow when this time is over. */
  nextProduct: string | null;
  startsAt: string;
  expiresAt: string;
  linkedToken: string | null;
  offerId: string | null;
  orderId: string | null;
  isTest: boolean;
  /** The account it was bought for, as the app told Google. */
  account: string | null;
  needsAcknowledgement: boolean;
}

const states: Record<string, Status> = {
  SUBSCRIPTION_STATE_PENDING: "pending",
  SUBSCRIPTION_STATE_ACTIVE: "active",
  SUBSCRIPTION_STATE_IN_GRACE_PERIOD: "grace",
  // Cancelled by the person: paid for until it expires.
  SUBSCRIPTION_STATE_CANCELED: "canceled",
  SUBSCRIPTION_STATE_ON_HOLD: "on_hold",
  SUBSCRIPTION_STATE_PAUSED: "paused",
  SUBSCRIPTION_STATE_EXPIRED: "expired",
  SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED: "expired",
};

const uuid = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

// deno-lint-ignore no-explicit-any
export function readSubscription(p: any, now = new Date()): Subscription | null {
  // During a change of plan there can be two lines; the one that runs longest
  // is the one that counts. A plan that is yet to start has no end.
  // deno-lint-ignore no-explicit-any
  const lines = [...(p?.lineItems ?? [])].filter((l: any) => typeof l?.productId === "string");
  lines.sort((a, b) => Date.parse(b.expiryTime ?? 0) - Date.parse(a.expiryTime ?? 0));
  const line = lines[0];
  // A state we have never heard of gives nothing away.
  const status = states[p?.subscriptionState];
  if (!line || !status) return null;
  const started = p.startTime ?? now.toISOString();
  const nextProduct = line.deferredItemReplacement?.productId ?? null;
  const account = p.externalAccountIdentifiers?.obfuscatedExternalAccountId ??
    // Bought again from Google Play itself, outside the app.
    p.outOfAppPurchaseContext?.expiredExternalAccountIdentifiers?.obfuscatedExternalAccountId ?? null;
  return {
    product: line.productId,
    basePlan: line.offerDetails?.basePlanId ?? null,
    status,
    autoRenews: line.autoRenewingPlan?.autoRenewEnabled === true || nextProduct !== null,
    trial: line.offerPhase?.freeTrial !== undefined && line.offerPhase?.freeTrial !== null,
    promoCode: line.signupPromotion?.vanityCode?.promotionCode ?? (line.signupPromotion?.oneTimeCode ? "one-time" : null),
    nextProduct,
    startsAt: started,
    expiresAt: line.expiryTime ?? started,
    linkedToken: p.linkedPurchaseToken ?? null,
    offerId: line.offerDetails?.offerId ?? null,
    orderId: line.latestSuccessfulOrderId ?? null,
    isTest: p.testPurchase !== undefined && p.testPurchase !== null,
    account: typeof account === "string" && uuid.test(account) ? account.toLowerCase() : null,
    needsAcknowledgement: p.acknowledgementState === "ACKNOWLEDGEMENT_STATE_PENDING" &&
      ["active", "grace", "canceled"].includes(status),
  };
}

/** The purchase a message from Google is about, or null for its test messages. */
export function readNotification(data: unknown, pkg: string): string | null {
  try {
    const n = JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(String(data)), (c) => c.charCodeAt(0))));
    if (n.packageName !== pkg) return null;
    const token = n.subscriptionNotification?.purchaseToken ??
      (n.voidedPurchaseNotification?.productType === 1 ? n.voidedPurchaseNotification.purchaseToken : null);
    return typeof token === "string" && token.length > 0 && token.length <= 4000 ? token : null;
  } catch {
    return null;
  }
}
