// What every function needs: the project's own keys, the caller, answers.
import { createClient, type SupabaseClient, type User } from "npm:@supabase/supabase-js@2.121.0";

/** The project's secret key. Older projects only have it under the old name. */
function secretKey(): string {
  const keys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
  return keys.default ?? Object.values(keys)[0] ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
}

let client: SupabaseClient | undefined;

/** Bypasses the access rules. Never hand its answers to a caller unchecked. */
export const admin = (): SupabaseClient =>
  client ??= createClient(Deno.env.get("SUPABASE_URL")!, secretKey(), {
    auth: { persistSession: false, autoRefreshToken: false },
  });

export const json = (status: number, body: unknown): Response =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

/** The signed-in person who is calling, checked with the auth server. */
export async function caller(req: Request): Promise<{ user: User; token: string } | null> {
  const token = req.headers.get("authorization")?.match(/^Bearer (.+)$/i)?.[1];
  if (!token) return null;
  const { data, error } = await admin().auth.getUser(token);
  return error || !data.user ? null : { user: data.user, token };
}

export async function rpc<T>(name: string, args: Record<string, unknown> = {}): Promise<T> {
  const { data, error } = await admin().rpc(name, args);
  if (error) throw new Error(`${name}: ${error.code ?? ""} ${error.message}`);
  return data as T;
}

/** Small JSON bodies only. */
export async function body(req: Request, limit = 20_000): Promise<Record<string, unknown> | null> {
  const text = await req.text();
  if (text.length > limit) return null;
  try {
    const v = text === "" ? {} : JSON.parse(text);
    return v !== null && typeof v === "object" && !Array.isArray(v) ? v : null;
  } catch {
    return null;
  }
}

/** Logs say what went wrong, never whose data it was. */
export const failed = (what: string, e: unknown) =>
  console.error(what, e instanceof Error ? e.message.slice(0, 300) : "unknown error");
