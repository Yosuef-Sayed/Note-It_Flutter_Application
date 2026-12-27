// What goes into the morning email.
import { escape, type Lang, layout } from "./email.ts";
import { occursOn } from "./recurrence.ts";

export interface DueTask {
  title: string;
  due: string;
  minute: number | null;
  /** 0 a task, 1 an event */
  kind: number;
  recurrence: unknown;
  done: boolean;
}
export interface Digest {
  user_id: string;
  email: string;
  display_name: string;
  locale: string;
  today: string;
  wants_daily: boolean;
  wants_overdue: boolean;
  tasks: DueTask[];
}

const words = {
  en: {
    subject: (n: number) => (n === 1 ? "1 thing for today" : `${n} things for today`),
    late: (n: number) => (n === 1 ? "1 task is overdue" : `${n} tasks are overdue`),
    hello: (name: string) => (name ? `Good morning, ${name}` : "Good morning"),
    today: "Today",
    overdue: "Overdue",
    more: (n: number) => `and ${n} more`,
    why: "You asked for this email in Note It!. To stop it, open Settings, then Account &amp; sync.",
  },
  ar: {
    subject: (n: number) =>
      n === 1 ? "حاجة واحدة النهارده" : n === 2 ? "حاجتين النهارده" : n <= 10 ? `${n} حاجات النهارده` : `${n} حاجة النهارده`,
    late: (n: number) =>
      n === 1 ? "مهمة واحدة متأخرة" : n === 2 ? "مهمتين متأخرين" : n <= 10 ? `${n} مهام متأخرة` : `${n} مهمة متأخرة`,
    hello: (name: string) => (name ? `صباح الخير يا ${name}` : "صباح الخير"),
    today: "النهارده",
    overdue: "متأخرة",
    more: (n: number) => `و${n} كمان`,
    why: "إنت طلبت الإيميل ده من <bdi>Note It!</bdi>. عشان توقفه افتح الإعدادات وبعدين الحساب والمزامنة.",
  },
};

const time = (minute: number, lang: Lang) =>
  new Intl.DateTimeFormat(lang === "ar" ? "ar-EG-u-nu-latn" : "en-US", { hour: "numeric", minute: "2-digit", timeZone: "UTC" })
    .format(new Date(minute * 60_000));

/** The email, or null when there is nothing worth sending one for. */
export function digest(d: Digest): { subject: string; html: string; text: string } | null {
  const lang: Lang = d.locale === "ar" ? "ar" : "en", w = words[lang];
  const today = !d.wants_daily ? [] : d.tasks
    .filter((t) => (t.recurrence ? occursOn(t.recurrence, d.today) && !t.done : t.due === d.today))
    .sort((a, b) => (a.minute ?? 9999) - (b.minute ?? 9999));
  // A past event isn't late, and a repeating task simply comes round again.
  const overdue = !d.wants_overdue ? [] : d.tasks.filter((t) => !t.recurrence && t.kind === 0 && t.due < d.today);
  if (today.length + overdue.length === 0) return null;

  const section = (name: string, list: DueTask[]) => {
    if (!list.length) return "";
    const rows = list.slice(0, 15).map((t) =>
      `<li style="margin:0 0 6px;"><bdi>${escape(t.title)}</bdi>${
        t.minute === null ? "" : ` <span style="color:#5E5A69;">· ${escape(time(t.minute, lang))}</span>`
      }</li>`
    );
    const more = list.length > 15 ? `<p style="margin:0 0 12px;color:#5E5A69;">${w.more(list.length - 15)}</p>` : "";
    return `<h2 style="margin:16px 0 8px;font-size:16px;">${name}</h2><ul style="margin:0 0 8px;padding-inline-start:20px;">${
      rows.join("")
    }</ul>${more}`;
  };
  const plain = (name: string, list: DueTask[]) =>
    list.length ? `${name}\n${list.slice(0, 15).map((t) => `- ${t.title}`).join("\n")}\n\n` : "";
  // Names and titles are what people typed: no line breaks in a header.
  const subject = (today.length ? w.subject(today.length) : w.late(overdue.length)).replace(/[\r\n]+/g, " ");
  const title = w.hello(d.display_name.trim());
  return {
    subject,
    html: layout({
      lang,
      preview: escape([...today, ...overdue].slice(0, 3).map((t) => t.title).join(" · ")),
      title: escape(title),
      content: section(w.today, today) + section(w.overdue, overdue),
      footer: w.why,
    }),
    text: `${title}\n\n${plain(w.today, today)}${plain(w.overdue, overdue)}${w.why.replace(/<[^>]+>/g, "").replace("&amp;", "&")}\n`,
  };
}
