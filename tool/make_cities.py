"""Makes assets/data/cities.tsv, the places of the world clock.

Source: GeoNames (https://www.geonames.org), licensed CC BY 4.0. Download
cities15000.zip, alternateNamesV2.zip and countryInfo.txt from
https://download.geonames.org/export/dump/ into one folder. Country names come
from the system's own language data (tool/regions.swift, `swift
tool/regions.swift > regions.tsv`).

    python3 -I tool/make_cities.py <folder> <regions.tsv> assets/data/cities.tsv
"""
import collections
import io
import re
import sys
import zipfile

SRC, REGIONS, OUT = sys.argv[1:4]

# Every listed town where most readers of the Arabic names live.
ARAB = set('EG SA AE KW QA BH OM YE JO PS LB SY IQ LY TN DZ MA SD MR SO DJ KM'.split())
# Not places one lives in, or parts of a city that is listed itself.
SKIP = {'PPLX', 'PPLH', 'PPLW', 'PPLQ', 'PPLCH', 'PPLS', 'PPLL', 'PPLF', 'PPLR', 'STLMT'}
ARABIC = re.compile(r'^[\u0621-\u064A\u0640\u064B-\u0652 \-()،.]+$')
LATIN = re.compile(r"^[\x20-\x7E\u00C0-\u00FF\u0100-\u0107\u010C-\u0113\u0118-\u011F\u0130-\u0131\u0141-\u0144\u0147\u0148\u0150-\u0153\u0158-\u0161\u016E-\u0171\u0178-\u017E\u0218-\u021B’]+$")
MACRON = re.compile('[āēīōūĀĒĪŌŪ]')

z = zipfile.ZipFile(f'{SRC}/cities15000.zip')
rows = [l.split('\t') for l in z.read('cities15000.txt').decode().splitlines()]
rows = [r for r in rows if r[7] not in SKIP and r[17]]
rows = [r for r in rows if int(r[14] or 0) >= 100_000 or r[7] in ('PPLC', 'PPLA', 'PPLG') or r[8] in ARAB]
rows.sort(key=lambda r: (-int(r[14] or 0), int(r[0])))

country_id, country_iso3 = {}, {}
for l in open(f'{SRC}/countryInfo.txt', encoding='utf-8'):
    if l.startswith('#') or not l.strip():
        continue
    p = l.rstrip('\n').split('\t')
    country_id[p[16]], country_iso3[p[0]] = p[0], p[1]

want = {r[0] for r in rows} | set(country_id)
names = {'ar': collections.defaultdict(list), 'en': collections.defaultdict(list)}
with zipfile.ZipFile(f'{SRC}/alternateNamesV2.zip').open('alternateNamesV2.txt') as f:
    for l in io.TextIOWrapper(f, 'utf-8'):
        p = l.rstrip('\n').split('\t')
        if p[1] in want and p[2] in names:
            # name, preferred, short, colloquial, historic
            names[p[2]][p[1]].append((p[3].strip(), p[4] == '1', p[6] == '1', p[7] == '1'))


# Not in the source: capitals, and towns many readers know.
OURS = {
    '1787093': 'يانتاي',
    '1791681': 'ويفانغ',
    '1793346': 'تانغشان',
    '1815456': 'تشانغتشو',
    '2037799': 'داتونغ',
    '1269843': 'حيدر أباد',
    '1255364': 'سورت',
    '12908892': 'تايبيه الجديدة',
    '1692192': 'كيزون سيتي',
    '1177662': 'جوجرانوالا',
    '5133273': 'كوينز',
    '3492908': 'سانتو دومينغو',
    '2422465': 'كوناكري',
    '1625084': 'تانغيرانغ',
    '1645524': 'ديبوك',
    '1622786': 'ماكاسار',
    '5110266': 'ذا برونكس',
    '3461786': 'غواروليوس',
    '2111149': 'سنداي',
    '472045': 'فورونيج',
    '3489854': 'كينغستون',
    '6611854': 'نايبيداو',
    '1164909': 'سيالكوت',
    '1166000': 'سرغودها',
    '1183880': 'بهاولبور',
    '12498284': 'إل ألتو',
    '1853195': 'ساكاي',
    '1855431': 'نيغاتا',
    '2389853': 'بانغي',
    '1858421': 'كوماموتو',
    '1854383': 'أوكاياما',
    '6955677': 'تشانكايا',
    '742394': 'كوتشوك شكمجة',
    '747323': 'إسنيورت',
    '751324': 'باغجلار',
    '4140963': 'واشنطن العاصمة',
    '1645528': 'دينباسار',
    '2165087': 'غولد كوست',
    '3658666': 'كوينكا',
    '7627067': 'بهجة ليفلر',
    '738377': 'عمرانية',
    '304531': 'مرسين',
    '738329': 'أوسكودار',
    '747340': 'إسنلر',
    '320857': 'بورنوفا',
    '741763': 'مالتبة',
    '747158': 'الفاتح',
    '739549': 'شيشلي',
    '306641': 'كوناك',
    '360890': 'الخصوص',
    '353802': 'كوم أمبو',
    '353219': 'السادس من أكتوبر',
    '361179': 'الحوامدية',
    '347907': 'سنورس',
    '4553433': 'تولسا',
    '5139568': 'ستاتن آيلاند',
    '3703443': 'بنما سيتي',
    '2515270': 'لاس بالماس',
    '2529013': 'تمارة',
    '2646003': 'إزلنغتون',
    '2655613': 'بيركنهيد',
    '2639577': 'ريدينغ',
    '2645425': 'هال',
    '106297': 'حفر الباطن',
    '101732': 'عنيزة',
    '101760': 'سلطانة',
    '13512674': 'لوسيل',
    '54225': 'مركا',
    '10920963': 'سلا الجديدة',
    '10374934': 'آيت ملول',
    '2552615': 'دار بوعزة',
    '2556272': 'برشيد',
    '2498392': 'العلمة',
    '2558470': 'الخميسات',
    '2545957': 'إنزكان',
    '286647': 'صحم',
    '2544001': 'القصر الكبير',
    '379302': 'الجنينة',
    '379149': 'المناقل',
    '2473164': 'سيدي حسين',
    '2467243': 'ساقية الدائر',
    '2467242': 'ساقية الزيت',
    '11204413': 'المروج',
    '2508287': 'عين البيضاء',
    '2530048': 'تاوريرت',
    '2554006': 'بوسكورة',
    '2548830': 'الفقيه بن صالح',
    '92511': 'قلعة سكر',
    '2549979': 'قلعة السراغنة',
    '2532945': 'سيدي سليمان',
    '2213618': 'قصر بن غشير',
    '2210394': 'تاجوراء',
    '10303650': 'سميل',
    '13631407': 'أبو الخصيب',
    '935264': 'سان دوني',
    '1282027': 'ماليه',
    '426272': 'غيتيغا',
    '921815': 'مامودزو',
    '3576022': 'سانت جونز',
    '7828758': 'سايبان',
    '2110257': 'تاراوا',
    '2135171': 'بورت فيلا',
    '2993458': 'موناكو',
    '3042091': 'سانت هيلير',
    '2113779': 'ماجورو',
    '4032402': 'نوكو ألوفا',
    '3041732': 'ماريهامن',
    '3579925': 'سانت جورجز',
    '2081986': 'باليكير',
    '2110394': 'فونافوتي',
    '3424934': 'سان بيير',
    '3579132': 'غوستافيا',
    '3578851': 'ماريغو',
    '3042030': 'فادوز',
    '3576994': 'كوكبرن تاون',
    '3573374': 'ذا فالي',
    '6691831': 'مدينة الفاتيكان',
    '4036284': 'ألوفي',
    '7304591': 'ويست آيلاند',
    '1546102': 'بورت أو فرانسيه',
    '3426466': 'غريتفيكن',
    '8063361': 'نجيرولمود',
}


def arabic(gid, row):
    found = [n for n in names['ar'][gid] if ARABIC.match(n[0]) and not n[3]]
    # Without a language of its own, but written with Arabic letters only.
    loose = [(n, False, False, False) for n in (row[3].split(',') if row else []) if ARABIC.match(n)]
    listed = [n for n in found if n[1]] or [n for n in found if not n[2]] or found
    best = None
    for n, *_ in listed or loose[:1]:
        n = re.sub(r'^(مدينة|محافظة|ولاية|بلدية) ', '', n)
        # "السويس" rather than "سويس" when both are on record.
        if best is None or n == 'ال' + best:
            best = n
    others = [n[0] for n in found if n[0] != best]
    if best:
        best = re.sub('[\u064B-\u0652\u0640]', '', best).split('،')[0].strip()
    return OURS.get(gid) or best or '', others


def english(gid, row):
    en = names['en'][gid]
    best = next((n[0] for n in en if n[1] and not n[2] and not n[3] and LATIN.match(n[0]) and not MACRON.search(n[0])), None)
    if best is None:
        best = row[1] if LATIN.match(row[1]) and not MACRON.search(row[1]) else row[2]
    others = [n[0] for n in en if n[0] != best and len(n[0]) > 1 and LATIN.match(n[0])]
    return best, others


regions = {}
for l in open(REGIONS, encoding='utf-8'):
    cc, en, ar = l.rstrip('\n').split('\t')
    regions[cc] = [en.replace('’', "'"), ar]
regions['PS'] = ['Palestine', 'فلسطين']
EXTRA = {
    'US': 'USA|America|أمريكا|الولايات المتحدة الأمريكية', 'GB': 'UK|Britain|England|بريطانيا|إنجلترا|انجلترا',
    'AE': 'UAE|Emirates', 'SA': 'KSA|السعودية', 'KR': 'Korea', 'TR': 'Turkey', 'CZ': 'Czech Republic',
    'NL': 'Holland', 'RU': 'Russian Federation', 'MM': 'Burma', 'CI': 'Ivory Coast', 'HK': 'هونغ كونغ',
}

zones = sorted({r[17] for r in rows})
zone_at = {n: i for i, n in enumerate(zones)}
seen, arabic_seen, out, used = {}, set(), [], set()
for r in rows:
    gid, cc = r[0], r[8]
    en, en_more = english(gid, r)
    ar, ar_more = arabic(gid, r)
    if cc in ARAB and not ar and int(r[14] or 0) < 100_000:
        continue  # nobody there would look for it in Latin letters
    # Some towns are on record twice, under two spellings.
    if ar and (cc, ar, r[17]) in arabic_seen:
        continue
    arabic_seen.add((cc, ar, r[17]))
    key = (cc, en.lower())
    if key in seen:
        # A second city of the same name: kept only where telling them apart
        # matters, that is in another time zone.
        if r[17] in seen[key] or cc != 'US':
            continue
        seen[key].add(r[17])
        en += f', {r[10]}'
        ar = f'{ar}، {r[10]}' if ar else ''
    else:
        seen[key] = {r[17]}
    more = list(dict.fromkeys(n for n in ar_more + en_more if n not in (en, ar) and '\t' not in n and '|' not in n))
    used.add(cc)
    out.append('\t'.join([gid, en, ar, cc, str(zone_at[r[17]]), '1' if r[7] == 'PPLC' else '', '|'.join(more[:6])]))

by_cc = {v: k for k, v in country_id.items()}
with open(OUT, 'w', encoding='utf-8') as f:
    f.write('\t'.join(zones) + '\n')
    for cc in sorted(used):
        en, ar = regions[cc]
        f.write('\t'.join([cc, en, ar, EXTRA.get(cc, '')]) + '\n')
    f.write('\n')
    f.write('\n'.join(out) + '\n')
no_ar = sum(1 for o in out if not o.split('\t')[2])
print(len(out), 'cities', len(used), 'countries', len(zones), 'zones', no_ar, 'without an Arabic name')
