// Scheduled (e.g. every 15 minutes via Supabase Cron) opt-in email digest:
// sends each opted-in user their daily summary at their chosen local time
// and an overdue reminder. Local notifications never depend on this.
//
// Secrets: RESEND_API_KEY, EMAIL_FROM ("Note It! <reminders@yourdomain>"),
//          CRON_SECRET (shared secret the scheduler sends as a header).
import { createClient } from "jsr:@supabase/supabase-js@2";

const strings = {
  en: { subject: "Your day at a glance", today: "Due today", overdue: "Overdue", none: "Nothing due today — enjoy it." },
  ar: { subject: "يومك في لمحة", today: "مستحقة اليوم", overdue: "متأخرة", none: "لا شيء مستحق اليوم — استمتع." },
};

function localParts(tz: string, d = new Date()) {
  const f = new Intl.DateTimeFormat("en-CA", { timeZone: tz, year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
  const p = Object.fromEntries(f.formatToParts(d).map((x) => [x.type, x.value]));
  return { date: `${p.year}-${p.month}-${p.day}`, minute: Number(p.hour) * 60 + Number(p.minute) };
}

const escape = (s: string) => s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);

Deno.serve(async (req) => {
  if (req.headers.get("x-cron-secret") !== Deno.env.get("CRON_SECRET")) return new Response("forbidden", { status: 403 });
  const apiKey = Deno.env.get("RESEND_API_KEY");
  const from = Deno.env.get("EMAIL_FROM");
  if (!apiKey || !from) return new Response("not configured", { status: 503 });

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data: prefs } = await admin.from("notification_prefs").select("*").or("email_daily.eq.true,email_overdue.eq.true");
  let sent = 0, failed = 0;
  for (const p of prefs ?? []) {
    let tz = p.timezone;
    try { localParts(tz); } catch { tz = "UTC"; }
    const now = localParts(tz);
    if (now.minute < p.daily_minute || p.last_daily_sent === now.date) continue;

    const { data: tasks } = await admin.from("tasks").select("title,due_date,due_minute")
      .eq("user_id", p.user_id).is("deleted_at", null).is("trashed_at", null).eq("is_done", false)
      .lte("due_date", now.date).limit(50);
    const due = (tasks ?? []).filter((t) => t.due_date === now.date);
    const overdue = (tasks ?? []).filter((t) => t.due_date < now.date);
    if (!p.email_daily && overdue.length === 0) continue;

    const { data: u } = await admin.auth.admin.getUserById(p.user_id);
    const to = u?.user?.email;
    if (!to) continue;
    const s = strings[p.locale === "ar" ? "ar" : "en"];
    const dir = p.locale === "ar" ? "rtl" : "ltr";
    const list = (items: { title: string }[]) => `<ul>${items.map((t) => `<li>${escape(t.title)}</li>`).join("")}</ul>`;
    const html = `<div dir="${dir}" style="font-family:system-ui,sans-serif">
      ${p.email_daily ? (due.length ? `<h3>${s.today}</h3>${list(due)}` : `<p>${s.none}</p>`) : ""}
      ${p.email_overdue && overdue.length ? `<h3>${s.overdue}</h3>${list(overdue)}` : ""}</div>`;

    const r = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: { Authorization: `Bearer ${apiKey}`, "content-type": "application/json" },
      body: JSON.stringify({ from, to, subject: s.subject, html }),
    });
    if (r.ok) {
      sent++;
      await admin.from("notification_prefs").update({ last_daily_sent: now.date }).eq("user_id", p.user_id);
    } else {
      failed++; // retried on the next run (last_daily_sent unchanged)
    }
  }
  return new Response(JSON.stringify({ sent, failed }), { headers: { "content-type": "application/json" } });
});
