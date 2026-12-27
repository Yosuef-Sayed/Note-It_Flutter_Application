// The look of every email Note It! sends. Tables and inline styles, because
// that is what mail apps understand.

export type Lang = "en" | "ar";
const colors = { paper: "#F5F4FB", card: "#FFFFFF", line: "#DEDBEC", ink: "#1A1630", soft: "#58536F", accent: "#5B4CF0", sun: "#FFC83D" };

export const escape = (s: string) =>
  s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);

export function layout({ lang, preview, title, content, footer }: {
  lang: Lang;
  /** Shown next to the subject in the inbox. */
  preview: string;
  title: string;
  content: string;
  footer: string;
}): string {
  const dir = lang === "ar" ? "rtl" : "ltr", side = lang === "ar" ? "right" : "left";
  const font = "-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,'Noto Sans Arabic',Tahoma,Arial,sans-serif";
  return `<!DOCTYPE html>
<html lang="${lang}" dir="${dir}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light">
<title>${title}</title>
</head>
<body style="margin:0;padding:0;background:${colors.paper};">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;">${preview}</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:${colors.paper};">
<tr><td align="center" style="padding:32px 16px;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:480px;">
<tr><td dir="ltr" align="${side}" style="padding:0 4px 16px;font-family:${font};font-size:20px;line-height:36px;font-weight:800;color:${colors.ink};"><span style="display:inline-block;width:36px;height:36px;margin-right:10px;border-radius:9px;background:${colors.accent};color:#FFFFFF;text-align:center;font-size:24px;line-height:32px;vertical-align:middle;">ن</span><span style="vertical-align:middle;">Note&nbsp;It!</span></td></tr>
<tr><td dir="${dir}" align="${side}" style="background:${colors.card};border:1px solid ${colors.line};border-top:5px solid ${colors.sun};border-radius:16px;padding:28px 24px;font-family:${font};font-size:16px;line-height:1.6;color:${colors.ink};">
<h1 style="margin:0 0 12px;font-size:22px;line-height:1.3;">${title}</h1>
${content}
</td></tr>
<tr><td dir="${dir}" align="${side}" style="padding:16px 4px 0;font-family:${font};font-size:13px;line-height:1.6;color:${colors.soft};">${footer}</td></tr>
</table>
</td></tr>
</table>
</body>
</html>`;
}
