"""Rebuild the character table (cmap) of every mushaf page font so Apple's font check accepts it.
The codes each font answers to stay exactly the same; only the table is written cleanly."""
import collections
import glob
import os
import sys

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._c_m_a_p import CmapSubtable

QCF = sys.argv[1] if len(sys.argv) > 1 else 'assets/qcf'


def sig(f):
    return tuple(sorted((t.platformID, t.platEncID, t.format) for t in f['cmap'].tables))


def sub(fmt, plat, enc, mapping):
    t = CmapSubtable.newSubtable(fmt)
    t.platformID, t.platEncID, t.language = plat, enc, 0
    t.cmap = dict(mapping)
    return t


sigs = collections.Counter()
bad = fixed = 0
for p in sorted(glob.glob(os.path.join(QCF, 'p*.ttf'))):
    try:
        f = TTFont(p)
        s = sig(f)
        sigs[s] += 1
        order = set(f.getGlyphOrder())
        best = {}
        # a Unicode table first, then anything else the font has, so no code is lost
        tabs = sorted(f['cmap'].tables, key=lambda t: 0 if t.isUnicode() else 1)
        for t in tabs:
            for code, g in t.cmap.items():
                if g in order and code not in best and 0 < code <= 0x10FFFF:
                    best[code] = g
        lost = sum(1 for t in f['cmap'].tables for g in t.cmap.values() if g not in order)
        if p.endswith(('p245.ttf', 'p244.ttf')) or lost:
            print('FONT', os.path.basename(p), s, 'codes', len(best), 'dangling', lost,
                  'glyphs', len(order), 'max', hex(max(best) if best else 0))
        bmp = {c: g for c, g in best.items() if c <= 0xFFFF}
        new = [sub(4, 0, 3, bmp), sub(4, 3, 1, bmp)]
        if len(bmp) != len(best):
            new += [sub(12, 0, 4, best), sub(12, 3, 10, best)]
        f['cmap'].tables = new
        tmp = p + '.tmp'
        f.save(tmp)
        chk = TTFont(tmp).getBestCmap()
        if chk != best:
            os.remove(tmp)
            raise ValueError('codes changed')
        os.replace(tmp, p)
        fixed += 1
    except Exception as e:  # noqa
        bad += 1
        print('FONT FAILED', os.path.basename(p), e)
print('fonts rebuilt', fixed, 'failed', bad)
for s, n in sigs.most_common():
    print('TABLES', n, s)
if bad:
    sys.exit(1)
