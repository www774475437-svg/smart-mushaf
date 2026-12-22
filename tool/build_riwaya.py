"""Builds the pages of a reading of the Quran other than Hafs, as مجمع الملك فهد printed it.

The Complex's data (via github.com/thetruetruth/quran-data-kfgqpc, from qurancomplex.gov.sa/techquran/dev)
gives, for every ayah, its page and the first and last of the page's 15 lines it is on. Where an ayah
runs over several lines, the place each line breaks is found here: every word is measured in the
reading's own font of the Complex, and the breaks are chosen so the lines of each run are as even as
the printed ones (all of them full). Lines no ayah is on are the surah headers and the basmala.

Out: assets-free files to be brought by the app: <id>.json.gz  {v, n, p: pages→15 lines, a: ayahs}
  a line: ["s", surah] | ["b"] | ["w", [[ayah index, word, end]...]] | null
"""
import glob, gzip, json, re, sys
import uharfbuzz as hb

READS = {'warsh': 'warsh', 'qaloon': 'qaloon', 'shouba': 'shouba', 'doori': 'doori',
         'soosi': 'soosi', 'bazzi': 'bazzi', 'qumbul': 'qumbul'}


def widths_fn(font_path):
    blob = hb.Blob.from_file_path(font_path)
    font = hb.Font(hb.Face(blob))
    cache = {}
    def w(t):
        if t not in cache:
            buf = hb.Buffer(); buf.add_str(t); buf.guess_segment_properties(); hb.shape(font, buf, {})
            cache[t] = sum(p.x_advance for p in buf.glyph_positions)
        return cache[t]
    return w


def build(src, rid):
    data = json.load(open(glob.glob(f'{src}/{rid}/data/*.json')[0]))
    W = widths_fn(glob.glob(f'{src}/{rid}/font/*.ttf')[0])
    space = W(' ')
    ayahs = []  # (surah, ayah, page, juz, [tokens], gstart, gend)
    for x in data:
        pg = str(x['page'])
        if '-' in pg:
            a, b = pg.split('-'); p1, p2 = int(a), int(b)
        else:
            p1 = p2 = int(pg)
        g1 = (p1 - 1) * 15 + x['line_start'] - 1
        g2 = (p2 - 1) * 15 + x['line_end'] - 1
        text = x['aya_text'].strip()
        parts = [t for t in re.split(r' +', text) if t]
        # the last word and its number stay together (the number is the ayah's end mark)
        toks = parts
        ayahs.append(dict(s=x['sura_no'], a=x['aya_no'], j=x['jozz'], toks=toks, g1=g1, g2=g2,
                          w=[W(t) for t in toks]))
    nlines = 604 * 15
    line_words = [None] * nlines
    covered = [False] * nlines
    for A in ayahs:
        for L in range(A['g1'], A['g2'] + 1):
            covered[L] = True
    # runs: ayahs tied together because each next one starts on the line the one before ends on
    i = 0
    n = len(ayahs)
    while i < n:
        j = i
        while j + 1 < n and ayahs[j + 1]['g1'] == ayahs[j]['g2']:
            j += 1
        toks = []
        for k in range(i, j + 1):
            A = ayahs[k]
            last = len(A['toks']) - 1
            for t_i, t in enumerate(A['toks']):
                toks.append((k, t, A['w'][t_i], A['g1'], A['g2'], t_i == 0, t_i == last))
        L0, L1 = ayahs[i]['g1'], ayahs[j]['g2']
        nl = L1 - L0 + 1
        T = len(toks)
        total = sum(t[2] for t in toks) + space * (T - nl)
        target = total / nl

        def allowed(q, line):
            t = toks[q]
            if not (t[3] <= line <= t[4]):
                return False
            if t[5] and t[3] != line:
                return False
            if t[6] and t[4] != line:
                return False
            return True

        pre = [0]
        for t in toks:
            pre.append(pre[-1] + t[2])
        INF = float('inf')
        best = [dict() for _ in range(nl + 1)]
        back = [dict() for _ in range(nl + 1)]
        best[0][0] = 0.0
        for l in range(nl):
            line = L0 + l
            for a_, cst in best[l].items():
                c = a_
                while c < T and allowed(c, line):
                    c += 1
                    wsum = pre[c] - pre[a_] + space * (c - a_ - 1)
                    v = cst + (wsum - target) ** 2
                    if v < best[l + 1].get(c, INF):
                        best[l + 1][c] = v
                        back[l + 1][c] = a_
        if T not in best[nl]:
            raise SystemExit(f'{rid}: no layout for run at line {L0} (surah {ayahs[i]["s"]}:{ayahs[i]["a"]})')
        c = T
        for l in range(nl, 0, -1):
            a_ = back[l][c]
            line_words[L0 + l - 1] = [(toks[q][0], toks[q][1]) for q in range(a_, c)]
            c = a_
        i = j + 1
    # the lines no ayah is on: the surah's header, and its basmala under it
    starts = {}
    for k, A in enumerate(ayahs):
        if A['a'] == 1:
            starts[A['g1']] = A['s']
    kinds = [None] * nlines
    for L in range(nlines):
        if covered[L]:
            continue
        # the next covered line
        M = L
        while M < nlines and not covered[M]:
            M += 1
        s = starts.get(M)
        if s is None:
            continue
        gap = M - L  # uncovered lines left before the surah
        if s == 9:
            kinds[L] = ['s', s] if gap == 1 else None
        elif gap == 2:
            kinds[L] = ['s', s]
        elif gap == 1:
            kinds[L] = ['b']
    pages = []
    for p in range(604):
        lines = []
        for l in range(15):
            L = p * 15 + l
            if line_words[L] is not None:
                ws = []
                for (k, t) in line_words[L]:
                    if '\xa0' in t:
                        word, num = t.split('\xa0', 1)
                        ws.append([k, word, 0])
                        ws.append([k, '\xa0' + num, 1])
                    else:
                        ws.append([k, t, 0])
                lines.append(['w', ws])
            else:
                lines.append(kinds[L])
        pages.append(lines)
    # the basmala in the reading's own spelling: the last four words of النمل 30, without its number
    b30 = next(A for A in ayahs if A['s'] == 27 and A['a'] == 30)['toks']
    bas = ' '.join(b30[-4:]).split('\xa0')[0]
    out = {'v': 1, 'id': rid, 'b': bas, 'p': pages, 'a': [[A['s'], A['a'], A['j']] for A in ayahs]}
    return out


if __name__ == '__main__':
    src, dst = sys.argv[1], sys.argv[2]
    for rid in (sys.argv[3:] or READS):
        o = build(src, rid)
        raw = json.dumps(o, ensure_ascii=False, separators=(',', ':')).encode()
        with gzip.open(f'{dst}/{rid}.json.gz', 'wb', 9) as f:
            f.write(raw)
        print(rid, len(raw) // 1024, 'KB')
