#!/usr/bin/env python3
"""Composes the store pictures from captures of the running app.

  python3 tool/store/compose.py [play|tablet|appstore|ipad|feature|portfolio|brand] [name...]

Captures come from the demo build (tool/demo) and are kept in
store/captures/{android,ios,ipad}/{en,ar}/NAME.png, dark ones as NAME_dark.png.
Every picture is an unretouched capture with a headline next to it: only the
phone's own status bar is cut off, because it shows the owner's other apps.
Needs a Chromium: set CHROMIUM, or have Playwright's headless shell installed.
"""
import glob
import html
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STORE = ROOT / 'store'
CHROMIUM = os.environ.get('CHROMIUM') or next(
    iter(sorted(glob.glob(os.path.expanduser('~/Library/Caches/ms-playwright/chromium_headless_shell-*/*/chrome-headless-shell')))), None)

IRIS, SUN, NIGHT, PAPER, INK, MOON = '#5B4CF0', '#FFC83D', '#120F20', '#F5F4FB', '#1A1630', '#F1EEFA'
LETTER = 'M12 47.5C16 41.5 24 37.5 33 37C30.5 56.5 37 66 51.5 66C66 66 72 56.5 71.3 40C71 34 69.8 28.5 67.8 23L78.5 20L87 28.8C89.2 37 89.2 46 87.6 53.5C83.3 75.5 69.5 88 49.5 88C26.5 88 12 73.5 12 47.5Z'

# background, text, softer text, brush under the marked words, the letter behind
SKINS = {
    'iris': (IRIS, '#FFFFFF', '#E3DFFF', '#FFC83D', '#6A5CF5'),
    'sun': (SUN, INK, '#4A3A10', '#FFFFFF', '#FFD163'),
    'night': (NIGHT, MOON, '#B9B3D0', '#5B4CF0', '#1C1831'),
    'paper': (PAPER, INK, '#58536F', '#FFC83D', '#E9E7F4'),
}

# name: capture, skin, headline ([words] get the brush), line below it. One pair per language.
SCENES = [
    ('today', 'today', 'iris',
     ('Your whole day [on one page]', 'Tasks, routines and notes, with or without internet'),
     ('يومك كله [في صفحة واحدة]', 'مهامك وعاداتك وملاحظاتك، بإنترنت أو من غيره')),
    ('voice', 'result', 'sun',
     ('Say it once. [It gets sorted.]', 'A recording becomes tasks, dates and ideas'),
     ('قُلها مرة [وتترتّب وحدها]', 'يتحوّل التسجيل إلى مهام ومواعيد وأفكار، على هاتفك نفسه')),
    ('notes', 'notes', 'paper',
     ('Notes that [look like yours]', 'Colors, card styles, checklists, files and code'),
     ('ملاحظات [على ذوقك]', 'ألوان وأشكال للبطاقات وقوائم وملفات وكود')),
    ('calendar', 'calendar_dark', 'night',
     ('See the month, [plan the day]', 'Month, week, day and agenda in one calendar'),
     ('شاهد شهرك [ورتّب يومك]', 'شهر وأسبوع ويوم وجدول في تقويم واحد')),
    ('scanner', 'scan', 'iris',
     ('From paper [to a note]', 'Arabic and English, with lists and tables'),
     ('من الورقة [إلى ملاحظة]', 'يقرأ الصفحات العربية والإنجليزية بقوائمها وجداولها')),
    ('flashcards', 'flashcards', 'sun',
     ('Study [a little every day]', 'Flashcards come back just before you forget them'),
     ('ذاكر [قليلًا كل يوم]', 'تعود البطاقة إليك قبل أن تنساها')),
    ('focus', 'pomodoro_dark', 'night',
     ('Focus with [a small friend]', 'A Pomodoro timer that also counts your week'),
     ('ركّز مع [رفيق صغير]', 'مؤقّت بومودورو يحسب أسبوعك أيضًا')),
    ('ai', 'models', 'paper',
     ('The AI [lives on your phone]', 'Download it once. Your words stay with you'),
     ('الذكاء [يعمل على هاتفك]', 'نزّله مرة واحدة، ويبقى كلامك وكتابتك معك')),
]

IPAD = ('today', 'notes', 'calendar', 'flashcards', 'focus')

CSS = f"""
@font-face {{ font-family: Kufam; src: url('file://{ROOT}/assets/fonts/Kufam-Variable.ttf'); font-weight: 400 900; }}
@font-face {{ font-family: Readex; src: url('file://{ROOT}/assets/fonts/ReadexPro-Variable.ttf'); font-weight: 200 700; }}
* {{ box-sizing: border-box; margin: 0; }}
html, body {{ width: 100%; height: 100%; overflow: hidden; }}
body {{ position: relative; font-family: Readex, sans-serif; -webkit-font-smoothing: antialiased; }}
.letter {{ position: absolute; }}
h1 {{ font-family: Kufam; font-weight: 700; letter-spacing: -.01em; text-wrap: balance; }}
.brush {{ position: relative; white-space: nowrap; display: inline-block; isolation: isolate; }}
.brush::before {{ content: ''; position: absolute; z-index: -1; inset: 60% -.18em 6% -.18em; background: var(--brush); clip-path: polygon(0 22%, 100% 0, 97.5% 88%, 50% 100%, 2.5% 84%); }}
[dir=rtl] .brush::before {{ inset: 72% -.18em -4% -.18em; transform: scaleX(-1); }}
.shot {{ position: absolute; overflow: hidden; }}
.shot img {{ display: block; width: 100%; }}
"""


def marked(text):
    return html.escape(text).replace('[', '<span class="brush">').replace(']', '</span>')


def render(body, css, out, w, h, alpha=False):
    with tempfile.TemporaryDirectory() as tmp:
        page = Path(tmp) / 'page.html'
        page.write_text(f'<!doctype html><meta charset="utf-8"><style>{CSS}{css}</style>{body}', encoding='utf-8')
        raw = Path(tmp) / 'out.png'
        subprocess.run([CHROMIUM, '--headless', '--hide-scrollbars', '--allow-file-access-from-files', '--force-device-scale-factor=1',
                        f'--user-data-dir={tmp}/profile', f'--window-size={w},{h}', '--virtual-time-budget=3000',
                        *(['--default-background-color=00000000'] if alpha else []),
                        f'--screenshot={raw}', page.as_uri()], check=True, capture_output=True)
        from PIL import Image
        im = Image.open(raw)
        assert im.size == (w, h), im.size
        out.parent.mkdir(parents=True, exist_ok=True)
        im.convert('RGBA' if alpha else 'RGB').save(out, optimize=True)
    print(out.relative_to(ROOT), out.stat().st_size // 1024, 'KB')


def capture(platform, lang, name):
    return STORE / 'captures' / platform / lang / f'{name}.png'


def scene(platform, lang, number, item, w, h):
    """One store picture: headline on top, the capture running off the bottom edge."""
    name, shot, skin, en, ar = item
    src = capture(platform, lang, shot)
    if not src.exists():
        return print('missing', src.relative_to(ROOT))
    head, line = en if lang == 'en' else ar
    bg, ink, soft, brush, letter = SKINS[skin]
    ipad, ios, k = platform == 'ipad', platform != 'android', w / (1500 if platform == 'ipad' else 1080)
    top = (430 if ios else 420) * k if h / w < 2 else 505 * k
    cut = 0 if ios else 118  # the phone's status bar, in capture pixels
    from PIL import Image
    sw, _ = Image.open(src).size
    width = (1230 if ipad else 840 if h / w < 2 else 872) * k
    edge = f'border: {2 * k}px solid {"#DEDBEC" if skin == "paper" else "#363052"};' if skin in ('paper', 'night') else ''
    css = f"""
    body {{ background: {bg}; --brush: {brush}; }}
    /* The capture falls into the letter's bowl, like the note in the logo. */
    .letter {{ width: {1480 * k}px; top: {top + 60 * k}px; left: {-205 * k}px; }}
    header {{ position: absolute; inset: {84 * k}px {80 * k}px auto; }}
    h1 {{ color: {ink}; font-size: {(92 if lang == 'en' else 96) * k}px; line-height: {1.12 if lang == 'en' else 1.3}; }}
    p {{ color: {soft}; font-size: {35 * k}px; line-height: 1.45; margin-top: {(22 if lang == 'en' else 14) * k}px; text-wrap: balance; }}
    .shot {{ width: {width}px; top: {top}px; left: {(w - width) / 2}px; height: {h}px; border-radius: {(40 if ipad else 72 if ios else 52) * k}px; {edge} box-shadow: 0 {30 * k}px {90 * k}px rgba(18, 15, 32, .28); background: {PAPER}; }}
    .shot img {{ margin-top: {-cut * width / sw}px; }}
    """
    body = f"""<body dir="{'rtl' if lang == 'ar' else 'ltr'}" lang="{lang}">
    <svg class="letter" viewBox="0 0 100 100"><path d="{LETTER}" fill="{letter}"/></svg>
    <header><h1>{marked(head)}</h1><p>{html.escape(line)}</p></header>
    <div class="shot"><img src="{src.as_uri()}"></div>"""
    folder = STORE / ('appstore/ipad' if ipad else 'appstore' if ios else 'play') / lang
    render(body, css, folder / f'{number:02d}_{name}.png', w, h)


def tablet(lang, number, item):
    """Google Play's tablet pictures, 16:9: headline on one side, the tablet capture on the other."""
    name, shot, skin, en, ar = item
    src = capture('ipad', lang, shot)
    if not src.exists():
        return print('missing', src.relative_to(ROOT))
    head, line = en if lang == 'en' else ar
    bg, ink, soft, brush, letter = SKINS[skin]
    edge = f'border: 3px solid {"#DEDBEC" if skin == "paper" else "#363052"};' if skin in ('paper', 'night') else ''
    css = f"""
    body {{ background: {bg}; --brush: {brush}; }}
    .letter {{ width: 1900px; top: 60px; inset-inline-start: -420px; }}
    header {{ position: absolute; inset-inline-start: 130px; top: 0; width: 1010px; height: 1440px; display: flex; flex-direction: column; justify-content: center; }}
    h1 {{ color: {ink}; font-size: {116 if lang == 'en' else 122}px; line-height: {1.14 if lang == 'en' else 1.32}; }}
    p {{ color: {soft}; font-size: 44px; line-height: 1.45; margin-top: 34px; text-wrap: balance; }}
    .shot {{ width: 1200px; height: 1440px; top: 120px; inset-inline-end: 110px; border-radius: 44px; {edge} box-shadow: 0 30px 90px rgba(18, 15, 32, .28); background: {PAPER}; }}
    .shot img {{ margin-top: {-60 * 1200 / 2064}px; }}
    """
    body = f"""<body dir="{'rtl' if lang == 'ar' else 'ltr'}" lang="{lang}">
    <svg class="letter" viewBox="0 0 100 100"><path d="{LETTER}" fill="{letter}"/></svg>
    <header><h1>{marked(head)}</h1><p>{html.escape(line)}</p></header>
    <div class="shot"><img src="{src.as_uri()}"></div>"""
    render(body, css, STORE / 'play' / lang / 'tablet' / f'{number:02d}_{name}.png', 2560, 1440)


def feature(lang):
    """The banner at the top of the Google Play page."""
    result, today = capture('android', lang, 'result'), capture('android', lang, 'today')
    if not result.exists() or not today.exists():
        return print('missing captures for the feature graphic', lang)
    head = 'Say it once.<br>[It gets sorted.]' if lang == 'en' else 'قُلها مرة<br>[وتترتّب وحدها]'
    head = head.replace('[', '<span class="brush">').replace(']', '</span>')
    side = 'inset-inline-end'
    css = f"""
    body {{ background: {IRIS}; --brush: {SUN}; }}
    .letter {{ width: 760px; top: -90px; inset-inline-start: -170px; }}
    .name {{ position: absolute; inset-inline-start: 48px; top: 56px; display: flex; align-items: center; gap: 14px; color: #fff; font: 700 44px/1 Kufam; }}
    .name svg {{ width: 62px; }}
    h1 {{ position: absolute; color: #fff; inset-inline-start: 48px; top: {196 if lang == 'en' else 172}px; font-size: {54 if lang == 'en' else 60}px; line-height: {1.2 if lang == 'en' else 1.4}; }}
    .shot {{ width: 300px; height: 600px; border-radius: 26px; box-shadow: 0 18px 50px rgba(18, 15, 32, .38); background: {PAPER}; }}
    .shot img {{ margin-top: -36px; }}
    .a {{ {side}: 212px; top: 96px; transform: rotate(-7deg); }}
    .b {{ {side}: -40px; top: 34px; transform: rotate(5deg); }}
    """
    body = f"""<body dir="{'rtl' if lang == 'ar' else 'ltr'}" lang="{lang}">
    <svg class="letter" viewBox="0 0 100 100"><path d="{LETTER}" fill="#6A5CF5"/></svg>
    <div class="name"><svg viewBox="8 2 84 90">{mark('#FFFFFF', SUN, '#CFC8FC')}</svg>نوتة</div><h1>{head}</h1>
    <div class="shot a"><img src="{today.as_uri()}"></div><div class="shot b"><img src="{result.as_uri()}"></div>"""
    render(body, css, STORE / 'play' / lang / 'feature_graphic.png', 1024, 500)


def mark(letter, dot, fold):
    """The logo: the letter noon, whose dot is a note falling into it."""
    return (f'<path d="{LETTER}" fill="{letter}"/><path d="M78.5 20C79.6 23.2 80.4 26 80.9 28.4C81.2 30 82.4 30.7 83.9 30.2L87 28.8Z" fill="{fold}"/>'
            f'<rect x="37.5" y="17" width="25" height="25" rx="3.2" transform="rotate(45 50 29.5)" fill="{dot}"/>')


def brand():
    """The name for the bottom of the splash screen, and the logo with the name next to it."""
    for theme, ink, letter, fold in (('light', INK, IRIS, '#B9B1FA'), ('dark', MOON, '#A79BFF', '#5D5594')):
        css = f'''
        body {{ display: grid; place-items: center; background: transparent; }}
        b {{ font: 700 150px/1 Kufam; color: {ink}; }}'''
        render('<body dir="rtl" lang="ar"><b>نوتة</b>', css, ROOT / f'assets/brand/branding_{theme}.png', 800, 320, alpha=True)
        css = f'''
        body {{ display: flex; align-items: center; justify-content: center; gap: 70px; background: transparent; }}
        svg {{ width: 520px; margin-top: 30px; }}
        div {{ text-align: center; }}
        b {{ display: block; font: 700 330px/1.25 Kufam; color: {ink}; }}
        i {{ display: block; font: 500 92px/1 Readex; letter-spacing: .34em; margin-right: -.34em; color: {ink}; opacity: .72; }}'''
        render(f'<body dir="rtl" lang="ar"><svg viewBox="8 2 84 90">{mark(letter, SUN, fold)}</svg>'
               '<div><b>نوتة</b><i dir="ltr">Nauta</i></div>', css, STORE / 'brand' / f'logo_{theme}.png', 1600, 700, alpha=True)


# Wide pictures for a portfolio or CV: three captures side by side.
SHOWCASE = [
    ('dashboard', 'iris', ('today_dark', 'today', 'calendar')),
    ('notes_and_tasks', 'paper', ('tasks', 'notes', 'note')),
    ('voice_and_ai', 'sun', ('scan', 'result', 'capture')),
]


def showcase(platform, lang, item):
    name, skin, shots = item
    files = [capture(platform, lang, s) for s in shots]
    if not all(f.exists() for f in files):
        return print('missing', [str(f.relative_to(ROOT)) for f in files if not f.exists()])
    bg, _, _, _, letter = SKINS[skin]
    css = f"""
    body {{ background: {bg}; }}
    .letter {{ width: 1900px; top: -260px; left: 250px; }}
    .shot {{ width: 600px; height: {600 * 2868 / 1320 if platform == 'ios' else 600 * 2280 / 1080}px; border-radius: 56px; box-shadow: 0 40px 110px rgba(18, 15, 32, .34); }}
    .shot img {{ margin-top: {0 if platform == 'ios' else -66}px; }}
    .s0 {{ left: 210px; top: 330px; }} .s1 {{ left: 900px; top: 150px; }} .s2 {{ left: 1590px; top: 330px; }}
    """
    body = f'<body dir="ltr"><svg class="letter" viewBox="0 0 100 100"><path d="{LETTER}" fill="{letter}"/></svg>' + ''.join(
        f'<div class="shot s{i}"><img src="{f.as_uri()}"></div>' for i, f in enumerate(files))
    render(body, css, STORE / 'portfolio' / f'{name}_{lang}.png', 2400, 1600)


def main():
    what, only = (sys.argv[1:2] or ['all'])[0], set(sys.argv[2:])
    if what in ('all', 'brand'):
        brand()
    chosen = lambda n: not only or n in only
    for lang in ('en', 'ar'):
        for i, item in enumerate(SCENES, 1):
            if not chosen(item[0]):
                continue
            if what in ('all', 'play'):
                scene('android', lang, i, item, 1080, 1920)
            # A simulator reports the Mac's memory on the page of the models.
            if what in ('all', 'appstore') and item[0] != 'ai':
                scene('ios', lang, i, item, 1320, 2868)
            if what in ('all', 'tablet') and item[0] in IPAD:
                tablet(lang, i, item)
            if what in ('all', 'ipad') and item[0] in IPAD:
                scene('ipad', lang, i, item, 2064, 2752)
        if what in ('all', 'feature'):
            feature(lang)
        if what in ('all', 'portfolio'):
            for item in SHOWCASE:
                if chosen(item[0]):
                    showcase('ios', lang, item)


if __name__ == '__main__':
    main()
