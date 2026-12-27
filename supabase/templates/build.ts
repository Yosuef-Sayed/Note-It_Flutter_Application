// Writes the emails of the sign-in server, in the same look as the morning
// email. They are pasted into the dashboard (Authentication > Emails), which
// has one version for everybody: so each says the same in both languages.
//
//   npx deno@2.9.10 run -A --no-lock supabase/templates/build.ts
import { layout } from "../functions/_shared/email.ts";

const code = `<p dir="ltr" style="margin:20px 0;padding:16px 0;background:#EDE7DA;border-radius:12px;text-align:center;font-family:'SF Mono',Menlo,Consolas,monospace;font-size:34px;font-weight:700;letter-spacing:8px;color:#1D1B24;">{{ .Token }}</p>`;
const p = (s: string) => `<p style="margin:0 0 8px;">${s}</p>`;
const ar = (title: string, ...lines: string[]) =>
  `<div dir="rtl" lang="ar" style="margin-top:20px;padding-top:20px;border-top:1px solid #E2DACB;text-align:right;"><h2 style="margin:0 0 8px;font-size:19px;line-height:1.4;">${title}</h2>${lines.map(p).join("")}</div>`;

const minutes = "It works once, for one hour.", minutesAr = "الرمز ده بيشتغل مرة واحدة ولمدة ساعة.";
const never = "Nobody from Note It! will ever ask you for this code.";
const neverAr = "محدش من <bdi>Note It!</bdi> هيطلب منك الرمز ده أبدًا.";
const footer = `${never}<br><span dir="rtl" lang="ar">${neverAr}</span><br><br>Need help? Write to <a href="mailto:yousef.sayed.hafeez@gmail.com" style="color:#5B4BE0;">yousef.sayed.hafeez@gmail.com</a>`;

const emails: Record<string, { subject: string; title: string; before: string; after: string; arabic: string }> = {
  // New people get the first, returning ones the second. Both just sign in.
  confirm_signup: {
    subject: "{{ .Token }} is your Note It! code",
    title: "Welcome! Here is your code",
    before: "Type it in the app to finish signing in.",
    after: `${minutes} If you didn't ask for it, ignore this email and nothing happens.`,
    arabic: ar("أهلًا بيك! ده رمز الدخول", "اكتبه في التطبيق عشان تكمّل الدخول.", `${minutesAr} لو مش إنت اللي طلبته، تجاهل الإيميل ده ومفيش حاجة هتحصل.`),
  },
  magic_link: {
    subject: "{{ .Token }} is your Note It! code",
    title: "Your sign-in code",
    before: "Type it in the app to sign in.",
    after: `${minutes} If you didn't ask for it, ignore this email: without the code nobody gets in.`,
    arabic: ar("رمز الدخول بتاعك", "اكتبه في التطبيق عشان تدخل.", `${minutesAr} لو مش إنت اللي طلبته، تجاهل الإيميل ده: من غير الرمز محدش يقدر يدخل.`),
  },
  change_email: {
    subject: "{{ .Token }} confirms your new Note It! email",
    title: "Confirm your new email address",
    before: "Your account will move to {{ .NewEmail }}. Type this code in the app to confirm.",
    after: `${minutes} If this wasn't you, don't share the code.`,
    arabic: ar("أكّد الإيميل الجديد", "حسابك هيتنقل للإيميل <bdi>{{ .NewEmail }}</bdi>. اكتب الرمز في التطبيق عشان تأكد.", `${minutesAr} لو مش إنت، ما تديش الرمز لحد.`),
  },
  reset_password: {
    subject: "{{ .Token }} is your Note It! recovery code",
    title: "Get back into your account",
    before: "Type this code in the app.",
    after: `${minutes} If you didn't ask for it, ignore this email.`,
    arabic: ar("ارجع لحسابك", "اكتب الرمز ده في التطبيق.", `${minutesAr} لو مش إنت اللي طلبته، تجاهل الإيميل ده.`),
  },
  reauthentication: {
    subject: "{{ .Token }} confirms it's you",
    title: "Is this you?",
    before: "Type this code in the app to go on.",
    after: `${minutes} If this wasn't you, don't share the code.`,
    arabic: ar("إنت اللي بتعمل ده؟", "اكتب الرمز ده في التطبيق عشان تكمّل.", `${minutesAr} لو مش إنت، ما تديش الرمز لحد.`),
  },
};

const here = new URL(".", import.meta.url).pathname;
const subjects: Record<string, string> = {};
for (const [name, e] of Object.entries(emails)) {
  const html = layout({
    lang: "en",
    preview: e.before.replace("{{ .NewEmail }}", "a new address"),
    title: e.title,
    content: p(e.before) + code + p(e.after) + e.arabic,
    footer,
  });
  Deno.writeTextFileSync(`${here}${name}.html`, html + "\n");
  subjects[name] = e.subject;
}
Deno.writeTextFileSync(`${here}subjects.json`, JSON.stringify(subjects, null, 2) + "\n");
