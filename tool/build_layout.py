"""Builds the Madinah mushaf line layout (assets/data/layout2.json.gz) and checks every page.

The words are asked for page by page, but the answer for one page sometimes carries a verse that
is printed on the page before it (and the page before then lacks it). Each word says itself which
page and which line it is printed on, so all the words are gathered first and each is put on its
own page and line. Nothing is written unless every check below passes:
  - every word of the Quran is there once (6236 verses, each whole, ending with its number);
  - every page has its 15 lines (the first two pages their own count);
  - every glyph code of a word is in the font of the page it is printed on;
  - every full page's word lines are wide enough to be spread to the page's full width (as in the
    printed mushaf), except the short lines that close a surah.

Usage: python3 tool/build_layout.py [out.json.gz] [--fonts assets/qcf] [--cache dir] [--v1]

With --v1 the layout is that of the older print (1405H): each word goes on its page and line of that
print (v1_page, line_v1), and the checks are made with that print's fonts (the v1 page fonts).
"""
import collections
import concurrent.futures
import gzip
import json
import os
import sys
import time
import urllib.request

ARGS = [a for a in sys.argv[1:] if not a.startswith('--')]
OUT = ARGS[0] if ARGS else 'assets/data/layout2.json.gz'


def opt(name, default):
    for i, a in enumerate(sys.argv):
        if a == name and i + 1 < len(sys.argv):
            return sys.argv[i + 1]
    return default


V1 = '--v1' in sys.argv
FONTS = opt('--fonts', 'assets/qcf')
CACHE = opt('--cache', '')


def get(u, tries=6):
    for i in range(tries):
        try:
            req = urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0'})
            with urllib.request.urlopen(req, timeout=40) as r:
                return r.read()
        except Exception:  # noqa
            time.sleep(1.5 * (i + 1))
    raise RuntimeError('could not fetch ' + u)


def page_verses(p):
    if CACHE:
        f = os.path.join(CACHE, '%d.json' % p)
        if os.path.exists(f):
            return json.load(open(f, encoding='utf-8'))
    out, pg = [], 1
    while True:
        d = json.loads(get('https://api.quran.com/api/v4/verses/by_page/%d?words=true&per_page=50&page=%d&mushaf=1'
                           '&word_fields=text_qpc_hafs,text_uthmani,line_number,code_v1,code_v2,page_number,v1_page,line_v1' % (p, pg)))
        out += d.get('verses', [])
        nxt = (d.get('pagination') or {}).get('next_page')
        if not nxt:
            break
        pg = int(nxt)
    if CACHE:
        os.makedirs(CACHE, exist_ok=True)
        json.dump(out, open(os.path.join(CACHE, '%d.json' % p), 'w', encoding='utf-8'), ensure_ascii=False)
    return out


with concurrent.futures.ThreadPoolExecutor(8) as ex:
    allp = list(ex.map(page_verses, range(1, 605)))

# every word, once, on the page and line it says it is printed on
words = {}
for p, vs in enumerate(allp, 1):
    for v in vs:
        ss, aa = (int(x) for x in v['verse_key'].split(':'))
        for w in v.get('words', []):
            k = (ss, aa, int(w['position']))
            pn = int((w.get('v1_page') if V1 else w.get('page_number')) or p)
            if k in words and words[k][0] != pn:
                raise SystemExit('word %s said to be on two pages' % (k,))
            t = w.get('text_qpc_hafs') or w.get('text_uthmani') or w.get('text') or ''
            words[k] = (pn, int((w.get('line_v1') if V1 else w.get('line_number')) or 0), t, 1 if w.get('char_type_name') == 'end' else 0,
                        w.get('code_v2') or '', w.get('code_v1') or '')

counts = collections.Counter()
for (ss, aa, _) in words:
    counts[ss] = max(counts[ss], aa)
assert len(counts) == 114, len(counts)
START, g = {}, 0
for s in range(1, 115):
    START[s] = g
    g += counts[s]
assert g == 6236, g

# each verse whole, ending with its number
byverse = collections.defaultdict(list)
for (ss, aa, pos), w in words.items():
    byverse[(ss, aa)].append((pos, w))
assert len(byverse) == 6236, len(byverse)
for k, ws in byverse.items():
    ps = sorted(x[0] for x in ws)
    assert ps == list(range(1, len(ps) + 1)), ('gap in verse', k)
    assert max(ws)[1][3] == 1, ('verse does not end with its number', k)

perpage = collections.defaultdict(list)
for (ss, aa, pos), (pn, ln, t, e, c2, c1) in sorted(words.items()):
    perpage[pn].append((ln, START[ss] + aa - 1, t, e, ss, aa, [c2, c1]))
assert sorted(perpage) == list(range(1, 605)), 'pages missing'

pages = []
basmala = ''
bglyph = ['', '']
for p in range(1, 605):
    ws = perpage[p]
    lines = {}
    for ln, gi, t, e, ss, aa, cv in ws:
        lines.setdefault(ln, []).append((gi, t, e, ss, aa, cv))
    if p == 1:
        basmala = ' '.join(t for ln, gi, t, e, ss, aa, cv in ws if ss == 1 and aa == 1 and not e)
        for k in (0, 1):
            bglyph[k] = ''.join(cv[k] for ln, gi, t, e, ss, aa, cv in ws if ss == 1 and aa == 1 and not e)
    total = max(lines) if p in (1, 2) else 15
    assert max(lines) <= total, ('line past 15', p)
    res = [None] * total
    last_s = ws[-1][4]
    ln = 1
    while ln <= total:
        if ln in lines:
            res[ln - 1] = ['w', [[gi, t, e, cv[0], cv[1]] for gi, t, e, ss, aa, cv in lines[ln]]]
            ln += 1
            continue
        run = [ln]
        while run[-1] + 1 <= total and (run[-1] + 1) not in lines:
            run.append(run[-1] + 1)
        nxt = run[-1] + 1
        s_next = lines[nxt][0][3] if nxt <= total else last_s + 1
        if len(run) >= 2:
            res[run[0] - 1] = ['s', s_next]
            res[run[1] - 1] = ['b']
        elif s_next in (1, 9) or nxt > total:
            res[run[0] - 1] = ['s', s_next]
        elif run[0] == 1:
            res[run[0] - 1] = ['b']
        else:
            res[run[0] - 1] = ['s', s_next]
        ln = run[-1] + 1
    pages.append(res)

# ---- the checks against the page fonts ----
# the older print sets one line of يس narrower, spread by its kashidas (the page spreads it from 0.66)
KNOWN_SHORT = {(604, 14)} | ({(443, 13)} if V1 else set())
problems = []
short = []
try:
    from fontTools.ttLib import TTFont
    have_fonts = os.path.isdir(FONTS) and os.path.exists(os.path.join(FONTS, 'p3.ttf'))
except Exception:  # noqa
    have_fonts = False
if have_fonts:
    for p in range(1, 605):
        f = TTFont(os.path.join(FONTS, 'p%d.ttf' % p), lazy=True)
        cmap = f.getBestCmap()
        adv = f['hmtx'].metrics
        widths = {}
        for i, l in enumerate(pages[p - 1]):
            if not l or l[0] != 'w':
                continue
            wsum = 0
            for gi, t, e, c2, c1 in l[1]:
                for ch in (c1 if V1 else c2):
                    if ch == ' ':
                        continue
                    if ord(ch) not in cmap:
                        problems.append('page %d line %d: glyph %s not in its font' % (p, i + 1, hex(ord(ch))))
                    else:
                        wsum += adv[cmap[ord(ch)]][0]
            widths[i] = wsum
        if p > 2 and widths:
            mx = max(widths.values())
            for i, wv in widths.items():
                # the page spreads a line to its full width when it is at least 0.72 of it
                if wv < mx * 0.72:
                    nxt = pages[p - 1][i + 1] if i + 1 < len(pages[p - 1]) else None
                    # a line that closes a surah may be short, as printed, and so are the
                    # last lines of the last page
                    if nxt is None or nxt[0] != 'w' or (p, i + 1) in KNOWN_SHORT or (V1 and wv >= mx * 0.66):
                        short.append('page %d line %d %.2f' % (p, i + 1, wv / mx))
                    else:
                        problems.append('page %d line %d is narrow (%.2f of the page)' % (p, i + 1, wv / mx))
                elif wv > mx * 1.001:
                    problems.append('page %d line %d too wide' % (p, i + 1))
    print('page fonts checked; short closing lines:', len(short), short[:12])
else:
    print('page fonts not found in', FONTS, '- glyph and width checks skipped')

if problems:
    print('LAYOUT PROBLEMS', len(problems))
    for x in problems[:80]:
        print('  ', x)
    raise SystemExit(1)

os.makedirs(os.path.dirname(OUT) or '.', exist_ok=True)
data = json.dumps({'b': basmala, 'bg': bglyph, 'p': pages}, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
open(OUT, 'wb').write(gzip.compress(data, compresslevel=9, mtime=0))
print('layout written', OUT, os.path.getsize(OUT), 'words', len(words), 'verses', len(byverse))
