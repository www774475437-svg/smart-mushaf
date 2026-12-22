"""Ties every word of a reading's pages to its ayah in the counting of Hafs (the app's own counting).

The pages of a reading (tool/build_riwaya.py) count their ayahs as that reading does. For the mushaf
page to behave the same in any reading (a long press opens the ayah's tafsir, the reciter is followed),
each word is matched here to the same word of the Madinah mushaf, surah by surah, and takes its ayah.
Out: <id>.g.gz beside the reading's pages: [g, n, g, n, ...], each ayah of the app's counting (g) and how
many of the reading's words and ayah numbers, in the order of its pages, belong to it.
"""
import difflib, gzip, json, re, sys, unicodedata

KEEP = re.compile('[\u0621-\u063A\u0641-\u064A\u0671]')


def norm(t):
    t = ''.join(c for c in unicodedata.normalize('NFD', t) if KEEP.match(c))
    return re.sub('[\u0671\u0623\u0625\u0622\u0621\u0624\u0626\u0627\u0649\u064A\u0648]', '', t)


def hafs(path):
    H = json.load(gzip.open(path))
    out, cur = {}, 0
    for pg in H['p']:
        for l in pg:
            if not l:
                continue
            if l[0] == 's':
                cur = l[1]
            elif l[0] == 'w':
                for w in l[1]:
                    if not w[2]:
                        out.setdefault(cur, []).append((w[0], norm(w[1])))
    return out


def tie(src, dst, hw):
    W = json.load(gzip.open(src))
    words = {}  # surah -> [word list refs]
    for pg in W['p']:
        for l in pg:
            if l and l[0] == 'w':
                for w in l[1]:
                    if not w[2]:
                        words.setdefault(W['a'][w[0]][0], []).append(w)
    loose = 0
    for s, ws in words.items():
        h = hw[s]
        a = [norm(w[1]) for w in ws]
        b = [x[1] for x in h]
        to = [None] * len(a)
        for i, j, n in difflib.SequenceMatcher(None, a, b, autojunk=False).get_matching_blocks():
            for k in range(n):
                to[i + k] = j + k
        # a word with no twin takes the place between its neighbours
        prev = -1
        for i in range(len(a)):
            if to[i] is None:
                nxt = next((to[k] for k in range(i + 1, len(a)) if to[k] is not None), len(b) - 1)
                to[i] = min(max(prev + 1, 0), nxt, len(b) - 1) if prev + 1 <= nxt else max(prev, 0)
                loose += 1
            prev = to[i]
        for w, j in zip(ws, to):
            w.append(h[j][0])
    # the ayah's number goes with the word before it; what is kept is short: each ayah of the app's
    # counting and how many of the reading's words (and numbers), in order, belong to it
    runs, cur_g = [], None
    for pg in W['p']:
        for l in pg:
            if l and l[0] == 'w':
                for w in l[1]:
                    g = cur_g if w[2] else w[3]
                    cur_g = g
                    if runs and runs[-2] == g:
                        runs[-1] += 1
                    else:
                        runs += [g, 1]
    with gzip.open(dst, 'wt', encoding='utf-8', compresslevel=9) as f:
        json.dump(runs, f, separators=(',', ':'))
    return loose


if __name__ == '__main__':
    hw = hafs(sys.argv[1])
    for rid in sys.argv[4:]:
        print(rid, 'loose words', tie(f'{sys.argv[2]}/{rid}.json.gz', f'{sys.argv[3]}/{rid}.g.gz', hw))
