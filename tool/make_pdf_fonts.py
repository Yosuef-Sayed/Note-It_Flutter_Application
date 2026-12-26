"""Builds the fonts used for PDF export from Readex Pro (SIL OFL 1.1).

PDF text is written glyph by glyph, so Arabic letters must be stored in their
joined shapes. The PDF library picks those shapes by their Unicode
"presentation form" codes, which the app font doesn't map. This script maps
each code to the glyph the font already uses for that shape, including the
lam-alef ligatures, and saves two static weights.

    pip install fonttools && python3 tool/make_pdf_fonts.py
"""
import pathlib
import unicodedata

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

FONTS = pathlib.Path(__file__).resolve().parent.parent / 'assets' / 'fonts'


def substitutions(font, tag):
    """Single and ligature substitutions of one GSUB feature."""
    gsub = font['GSUB'].table
    single, ligatures = {}, {}
    for rec in gsub.FeatureList.FeatureRecord:
        if rec.FeatureTag != tag:
            continue
        for i in rec.Feature.LookupListIndex:
            for st in gsub.LookupList.Lookup[i].SubTable:
                st = getattr(st, 'ExtSubTable', st)
                if st.LookupType == 1:
                    single.update(st.mapping)
                elif st.LookupType == 4:
                    for first, ligs in st.ligatures.items():
                        for lig in ligs:
                            ligatures[(first, *lig.Component)] = lig.LigGlyph
    return single, ligatures


def build(weight, name):
    font = TTFont(FONTS / 'ReadexPro-Variable.ttf')
    font = instantiateVariableFont(font, {'wght': weight, 'HEXP': 0})
    cmap = dict(font.getBestCmap())
    shapes = {t: substitutions(font, t)[0] for t in ('init', 'medi', 'fina')}
    joined = {}
    for t in ('rlig', 'liga', 'dlig', 'ccmp'):
        for k, v in substitutions(font, t)[1].items():
            joined.setdefault(k, v)

    added, missing = {}, []
    for code in [*range(0xFB50, 0xFDFE), *range(0xFE80, 0xFEFD)]:
        parts = unicodedata.decomposition(chr(code)).split()
        if not parts:
            continue
        form, base = parts[0], [int(x, 16) for x in parts[1:]]
        if any(b not in cmap for b in base):
            continue
        glyphs = [cmap[b] for b in base]
        if len(glyphs) == 1:
            tag = {'<initial>': 'init', '<medial>': 'medi', '<final>': 'fina'}.get(form)
            glyph = shapes[tag].get(glyphs[0]) if tag else glyphs[0]
        elif len(glyphs) == 2 and 0xFEF5 <= code <= 0xFEFC:
            lam, alef = glyphs
            fina = shapes['fina'].get(alef, alef)
            first = shapes['medi' if form == '<final>' else 'init'].get(lam, lam)
            glyph = joined.get((first, fina)) or joined.get((first, alef)) or joined.get((lam, alef))
        else:
            continue
        if glyph:
            added[code] = glyph
        else:
            missing.append(f'{code:04X}')
    for table in font['cmap'].tables:
        if table.isUnicode():
            table.cmap.update(added)

    options = subset.Options()
    options.layout_features = []
    options.drop_tables += ['GSUB', 'GPOS', 'GDEF', 'STAT', 'DSIG']
    options.name_IDs = ['*']
    s = subset.Subsetter(options)
    s.populate(unicodes=list(font.getBestCmap()))
    s.subset(font)
    out = FONTS / f'{name}.ttf'
    font.save(out)
    print(name, len(added), 'joined shapes,', out.stat().st_size // 1024, 'KB; missing:', ' '.join(missing) or 'none')


if __name__ == '__main__':
    build(400, 'ReadexPdf-Regular')
    build(700, 'ReadexPdf-Bold')
