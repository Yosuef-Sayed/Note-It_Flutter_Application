// Whether a repeating task falls on a day. The same rules as the app's
// lib/domain/entities/recurrence.dart; both are checked with the same cases.

const DAY = 86_400_000;
const parse = (key: unknown): number | null => {
  if (typeof key !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(key)) return null;
  const t = Date.parse(`${key}T00:00:00Z`);
  return Number.isNaN(t) || new Date(t).toISOString().slice(0, 10) !== key ? null : t;
};
/** Monday = 1 … Sunday = 7. */
const weekday = (t: number) => new Date(t).getUTCDay() || 7;
const monday = (t: number) => t - (weekday(t) - 1) * DAY;

/** Jan 31 plus a month is the last day of February. */
function addMonths(t: number, months: number): number {
  const d = new Date(t), total = d.getUTCFullYear() * 12 + d.getUTCMonth() + months;
  const y = Math.floor(total / 12), m = total % 12;
  return Date.UTC(y, m, Math.min(d.getUTCDate(), new Date(Date.UTC(y, m + 1, 0)).getUTCDate()));
}

export function occursOn(rule: unknown, day: string): boolean {
  let r = rule as Record<string, unknown> | null;
  if (typeof rule === "string") {
    try {
      r = JSON.parse(rule);
    } catch {
      return false;
    }
  }
  if (!r || typeof r !== "object") return false;
  const start = parse(r.start), on = parse(day), until = parse(r.until);
  const every = Number(r.interval ?? 1), count = Number(r.count ?? 0);
  if (start === null || on === null || !Number.isInteger(every) || every < 1 || every > 999) return false;
  if (on < start || (until !== null && on > until)) return false;
  const set = Array.isArray(r.weekdays) ? r.weekdays.filter((w) => Number.isInteger(w) && w >= 1 && w <= 7) : [];
  const weekdays = set.length ? [...new Set(set)] : [weekday(start)];

  const matches = (t: number): boolean => {
    const a = new Date(start), b = new Date(t);
    const months = (b.getUTCFullYear() - a.getUTCFullYear()) * 12 + b.getUTCMonth() - a.getUTCMonth();
    switch (r!.freq) {
      case "daily":
        return ((t - start) / DAY) % every === 0;
      case "weekly":
        return weekdays.includes(weekday(t)) && ((monday(t) - monday(start)) / (7 * DAY)) % every === 0;
      case "monthly":
        return months % every === 0 && addMonths(start, months) === t;
      case "yearly":
        return months % (12 * every) === 0 && addMonths(start, months) === t;
      default:
        return false;
    }
  };
  if (!matches(on)) return false;
  if (!(count > 0)) return true;
  let n = 0;
  for (let t = start; t <= on; t += DAY) if (matches(t) && ++n > count) return false;
  return true;
}
