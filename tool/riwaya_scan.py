"""صفحات مصحف رواية بخط اليد من نسخته المصوّرة التي نشرها مجمع الملك فهد (PDF صفحاته صور)، حين لا يكون
للرواية ملف رقمي بطبقاته (السوسي...). يصنع ما يصنعه tool/riwaya_hand.py بالصيغة نفسها:
  t/NNN.webp  كتابة الصفحة (اسم السورة والبسملة والآيات، حبرها الأسود وحده بلا إطار ولا زخرفة)
  m/NNN.webp  علامات أواخر الآيات وأرقامها
  index.json.gz  لكل صفحة إطارها (vb) وحدود حبرها (bb) وآياتها: [السورة، الآية، مركز العلامة x y، مستطيلات سطورها]
                 ومعها h: أسماء السور في الصفحة [السورة، أعلى، أسفل]، و f: 1 (سطورها كما في الصورة، وقد تخالف سطور الخط)

  python3 tool/riwaya_scan.py <مجلد صور الصفحات: NNN.png برقم صفحة المصحف> <ملف الرواية id.json.gz> <المخرج> [من-إلى]

مواضع الآيات تؤخذ من الصورة نفسها: علامات أواخر الآيات تُعرف بحشوها الرمادي، وتُرتّب سطراً سطراً من اليمين،
وعددها في كل صفحة يجب أن يساوي عدد أواخر الآيات في صفحة الرواية نفسها؛ الصفحة التي لا يتطابق عددها تُذكر ولا تُصنع.
"""
import gzip, json, os, re, sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image
from scipy import ndimage

W = int(os.environ.get('W', '960'))
LEVELS = max(2, int(os.environ.get('LEVELS', '6')))
PITCH = 35.6  # ارتفاع السطر بوحدات الصفحة، كما في الصفحات الرقمية
# قياسات النسخة المصوّرة (بكسل الصورة): عرض ما بين خطّي الإطار، وبُعد السطر عن السطر، وأول سطر تحت الإطار
INNER_W = 1020
LINE = 107.25
FIRST = 15.8
U = PITCH / LINE  # من بكسل الصورة إلى وحدات الصفحة
SC = W / INNER_W  # من بكسل الصورة إلى بكسل المخرج
NUM = re.compile('^[\u0660-\u0669]+$')
# الصفحتان الأوليان: كتابتهما في دائرة، سطورها أقرب
OPEN_LINE = 86.9
OPEN_FIRST = 131.6
# وكتابتهما في الدائرة أضيق من سطور الصفحات: تُكبّر قليلاً لتقرب من عرض الصفحة كما في مصاحف الروايات الأخرى
OPEN_SCALE = 1.15


def save(a, path):
    step = 255 / (LEVELS - 1)
    a = (np.round(a / step) * step).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(a, 'L')
    z = Image.new('L', im.size, 0)
    Image.merge('RGBA', (z, z, z, im)).save(path, 'WEBP', lossless=True, quality=90, method=4)


def load(src, p):
    im = np.asarray(Image.open(os.path.join(src, '%03d.png' % p)).convert('RGB')).astype(np.int32)
    lum = (im[..., 0] * 299 + im[..., 1] * 587 + im[..., 2] * 114) // 1000
    col = (im.max(2) - im.min(2)) > 40
    return lum, col


def frame(lum, col):
    """ما بين خطّي الإطار الداخليين: x0, y0, x1, y1"""
    H, Wd = lum.shape
    cc = col[H // 4:H * 3 // 4].mean(0)
    cx = Wd // 2
    l = cx
    while l > 0 and cc[l] < 0.3:
        l -= 1
    r = cx
    while r < Wd - 1 and cc[r] < 0.3:
        r += 1
    if l == 0 or r == Wd - 1:
        raise ValueError('frame sides not found')
    dark = lum < 120
    # الخط الداخلي يميناً ويساراً: آخر عمود داكن بطوله بعد الشريط الملوّن
    dc = dark[H // 4:H * 3 // 4].mean(0)
    xl = max(x for x in range(l, l + 24) if dc[x] > 0.6)
    xr = min(x for x in range(r - 24, r + 1) if dc[x] > 0.6)
    x0, x1 = xl + 3, xr - 2
    dr = dark[:, x0 + 100:x1 - 100].mean(1)
    # خطّا الإطار أعلى وأسفل في موضع معلوم من الصورة (شريط اسم السورة تحته خطوط داكنة أيضاً، فلا يُبحث أبعد)
    tops = [y for y in range(268, 283) if dr[y] > 0.6]
    bots = [y for y in range(1905, 1918) if dr[y] > 0.6]
    if not tops or not bots:
        raise ValueError('frame top or bottom not found')
    return x0, max(tops) + 3, x1, min(bots) - 2


def head_slots(sub_col):
    """السطور التي فيها شريط اسم سورة: أكثرها زخرفة ملوّنة"""
    out = []
    for k in range(15):
        a, b = int(FIRST + k * LINE), int(FIRST + (k + 1) * LINE)
        if sub_col[a:b].mean() > 0.12:
            out.append(k)
    return out


def find_marks(lum, col, skip_rows):
    """علامات أواخر الآيات: حشوها رمادي، قد تقطعه أرقامها قطعاً. تُعاد: (صندوق العلامة، قناع بكسلاتها)"""
    h, w = lum.shape
    mid = ndimage.binary_opening((lum > 120) & (lum < 225) & ~col, iterations=2)
    lab, n = ndimage.label(mid)
    cand = []
    for i, sl in enumerate(ndimage.find_objects(lab)):
        hh, ww = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if 8 <= ww <= 70 and 8 <= hh <= 50:
            cy = (sl[0].start + sl[0].stop) / 2
            if any(a <= cy < b for a, b in skip_rows):
                continue
            cand.append([sl[1].start, sl[0].start, sl[1].stop, sl[0].stop, [i + 1]])
    # القطع المتجاورة علامة واحدة
    merged = True
    while merged:
        merged = False
        for i in range(len(cand)):
            for j in range(i + 1, len(cand)):
                a, b = cand[i], cand[j]
                if a[0] - 6 < b[2] and b[0] - 6 < a[2] and a[1] - 6 < b[3] and b[1] - 6 < a[3]:
                    cand[i] = [min(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), max(a[3], b[3]), a[4] + b[4]]
                    del cand[j]
                    merged = True
                    break
            if merged:
                break
    dark = lum < 150
    marks = []
    for x0, y0, x1, y1, ids in cand:
        if not (36 <= x1 - x0 <= 64 and 24 <= y1 - y0 <= 46):
            continue
        a, b, c, d = max(0, x0 - 12), max(0, y0 - 18), min(w, x1 + 12), min(h, y1 + 14)
        fill = np.isin(lab[b:d, a:c], ids)
        hull = ndimage.binary_fill_holes(ndimage.binary_closing(np.pad(fill, 8), iterations=6))[8:-8, 8:-8]
        near = ndimage.binary_dilation(hull, iterations=3)
        dl, dn = ndimage.label(dark[b:d, a:c], structure=np.ones((3, 3)))
        keep = np.unique(dl[near & (dl > 0)])
        px = np.isin(dl, keep) & (dl > 0)
        if not px.any():
            continue
        ys, xs = np.nonzero(px | hull)
        # ما حول بكسلاتها من ظلّ الحافة يخرج معها، إلا ما كان من حرف مجاور
        other = ndimage.binary_dilation(dark[b:d, a:c] & ~px, iterations=1)
        mask = ndimage.binary_dilation(px, iterations=3) & ~other
        marks.append(((a + xs.min(), b + ys.min(), a + xs.max() + 1, b + ys.max() + 1), (a, b, c, d), mask))
    return marks


def name_ink(lum, col, ink, a, b):
    """في شريط اسم السورة (الصفوف a..b): حبر الاسم وحده، وهو ما داخل لوحته الرمادية"""
    grey = (lum[a:b] > 175) & (lum[a:b] < 240) & ~col[a:b]
    lab, n = ndimage.label(grey)
    if n == 0:
        return np.zeros_like(ink[a:b])
    sizes = ndimage.sum(grey, lab, range(1, n + 1))
    plate = lab == (int(np.argmax(sizes)) + 1)
    inside = ndimage.binary_erosion(ndimage.binary_fill_holes(plate), iterations=5)
    out = np.zeros_like(ink[a:b])
    out[inside] = ink[a:b][inside]
    return out


def walk(slots, by, solid, w, first, ayahs, U=U):
    """آيات الصفحة: لكل آية مركز علامتها ومستطيلات سطورها. slots: (أعلى، أسفل، نوعه) لكل سطر"""
    out_a, heads = [], []
    cur, rect = first, []

    def seg(y1, y2, xa, xb):
        xa, xb = max(0, int(xa)), min(w, int(xb))
        if xb - xa < 6:
            return None
        colsum = solid[int(y1):int(y2), xa:xb].sum(0)
        if (colsum > 1).sum() < 6:
            return None
        xs = np.nonzero(colsum > 1)[0]
        return xa + xs[0], xa + xs[-1] + 1

    for k, (y1, y2, kind) in enumerate(slots):
        if kind == 's':
            # اسم السورة التي تبدأ بعده: آيتها الأولى هي التالية
            if rect:
                raise ValueError('a surah name inside an ayah (line %d)' % k)
            heads.append([ayahs[cur][0] if cur < len(ayahs) else 0, round(y1 * U, 2), round(y2 * U, 2)])
            continue
        if kind != 'w':
            continue
        right = w
        for (m, _, _) in by.get(k, []):
            r = seg(y1, y2, m[2], right)
            rect += [round(m[0] * U, 2), round(y1 * U, 2), round((r[1] if r else right) * U, 2), round(y2 * U, 2)]
            if cur >= len(ayahs):
                raise ValueError('more marks than ayahs')
            out_a.append([ayahs[cur][0], ayahs[cur][1], round((m[0] + m[2]) / 2 * U, 2), round((m[1] + m[3]) / 2 * U, 2), rect])
            cur, rect, right = cur + 1, [], m[0]
        r = seg(y1, y2, 0, right)
        if r and cur < len(ayahs):
            rect += [round(r[0] * U, 2), round(y1 * U, 2), round(r[1] * U, 2), round(y2 * U, 2)]
    if rect:
        out_a.append([ayahs[cur][0], ayahs[cur][1], None, None, rect])
    return out_a, heads


def want(lines):
    """من ملف الرواية: أول آية في الصفحة، وعدد أواخر الآيات فيها"""
    first, ends = None, 0
    for l in lines:
        if l and l[0] == 'w':
            for wd in l[1]:
                if first is None:
                    first = wd[0]
                # رقم الآية وحده علامة آخرها (علامة الربع تأتي مع كلمتها، وليست آخر آية)
                ends += 1 if wd[2] and NUM.match(wd[1].strip().replace('\u00a0', '')) else 0
    if first is None:
        raise ValueError('no words in the reading page')
    return first, ends


def finish(p, out, ink, mark_a, out_a, heads, U=U):
    h, w = ink.shape
    name = '%03d' % p
    size = (int(round(w * SC)), int(round(h * SC)))
    t_img = np.asarray(Image.fromarray(ink.astype(np.uint8), 'L').resize(size, Image.LANCZOS)).astype(np.float32)
    m_img = np.asarray(Image.fromarray(mark_a.astype(np.uint8), 'L').resize(size, Image.LANCZOS)).astype(np.float32)
    save(t_img, os.path.join(out, 't', name + '.webp'))
    save(m_img, os.path.join(out, 'm', name + '.webp'))
    vb = [0, 0, round(w * U, 2), round(h * U, 2)]
    ys, xs = np.nonzero((ink > 60) | (mark_a > 60))
    bb = [round(xs.min() * U, 2), round(ys.min() * U, 2), round((xs.max() + 1) * U, 2), round((ys.max() + 1) * U, 2)] if len(xs) else vb
    meta = {'vb': vb, 'bb': bb, 'a': out_a, 'h': heads, 'f': 1}
    return p, meta, size, os.path.getsize(os.path.join(out, 't', name + '.webp')), os.path.getsize(os.path.join(out, 'm', name + '.webp'))


def split_marks(ink, marks):
    """العلامات تخرج من صورة الكتابة إلى صورتها"""
    mark_a = np.zeros_like(ink)
    for (_, (a, b, c, d), mask) in marks:
        mark_a[b:d, a:c][mask] = ink[b:d, a:c][mask]
        ink[b:d, a:c][mask] = 0
    return mark_a


def page(job):
    try:
        return (_open(job) if job[0] <= 2 else _page(job)) + (None,)
    except Exception as e:  # noqa: BLE001
        return job[0], None, None, 0, 0, '%s: %s' % (type(e).__name__, str(e)[:300])


def _page(job):
    p, src, lines, ayahs, out = job
    lum, col = load(src, p)
    x0, y0, x1, y1 = frame(lum, col)
    if not INNER_W - 12 <= x1 - x0 <= INNER_W + 12 or not 1610 <= y1 - y0 <= 1645:
        raise ValueError('frame %d..%d x %d..%d' % (x0, x1, y0, y1))
    lum, col = lum[y0:y1, x0:x1], col[y0:y1, x0:x1]
    h, w = lum.shape
    heads = head_slots(col)
    rows = [(max(0, int(FIRST + k * LINE)), min(h, int(FIRST + (k + 1) * LINE))) for k in range(15)]
    first, ends = want(lines)
    kinds = ['s' if k in heads else 'w' for k in range(15)]
    marks = find_marks(lum, col, [rows[k] for k in heads])
    if len(marks) != ends:
        raise ValueError('marks %d, ayah ends %d' % (len(marks), ends))
    by = {}
    for m in marks:
        cy = (m[0][1] + m[0][3]) / 2
        k = min(14, max(0, int((cy - FIRST) // LINE)))
        by.setdefault(k, []).append(m)
    for k in by:
        by[k].sort(key=lambda m: -m[0][0])
    # البسملة: السطر الذي بعد الشريط، والسورة تُعرف بعدّ الآيات إلى الشريط
    cur = first
    for k in range(15):
        if kinds[k] == 's':
            s_no = ayahs[cur][0] if cur < len(ayahs) else 0
            if s_no not in (1, 9) and k + 1 < 15 and kinds[k + 1] == 'w' and not by.get(k + 1):
                kinds[k + 1] = 'b'
        else:
            cur += len(by.get(k, []))
    # صفحة تبدأ بأول سورة واسمها في آخر الصفحة التي قبلها: سطرها الأول بسملتها
    if p > 1 and kinds[0] == 'w' and ayahs[first][1] == 1 and ayahs[first][0] not in (1, 9) and not by.get(0) and _starts_fresh(lines):
        pl, pc = load(src, p - 1)
        try:
            px0, py0, px1, py1 = frame(pl, pc)
            if 14 in head_slots(pc[py0:py1, px0:px1]):
                kinds[0] = 'b'
        except ValueError:
            pass
    ink = np.clip((170 - lum) * 255 // 110, 0, 255).astype(np.int32)
    ink[ndimage.binary_dilation(col, iterations=1)] = 0
    crow = col.mean(1)
    drow = (lum < 120).mean(1)
    for k in heads:
        # الشريط أطول من سطره قليلاً: يُمسح كله بخطوطه، ويبقى الاسم
        a, b = rows[k]
        while a > 0 and crow[a - 1] > 0.2:
            a -= 1
        while b < h and crow[b] > 0.2:
            b += 1
        # خطّا الشريط الخارجيان: سطران داكنان بعرض الصفحة فوق الزخرفة وتحتها
        up = [y for y in range(max(0, a - 34), a) if drow[y] > 0.5]
        dn = [y for y in range(b, min(h, b + 34)) if drow[y] > 0.5]
        a, b = max(0, (min(up) if up else a) - 4), min(h, (max(dn) if dn else b) + 5)
        ink[a:b] = name_ink(lum, col, ink, a, b)
    mark_a = split_marks(ink, marks)
    solid = ink > 60
    slots = [(rows[k][0], rows[k][1], kinds[k]) for k in range(15)]
    out_a, hs = walk(slots, {k: [(m[0], m[1], m[2]) for m in v] for k, v in by.items()}, solid, w, first, ayahs)
    return finish(p, out, ink, mark_a, out_a, hs)


def _starts_fresh(lines):
    """الصفحة في ملف الرواية تبدأ بسورة جديدة"""
    for l in lines:
        if l:
            return l[0] in ('s', 'b')
    return False


def _open(job):
    """الصفحتان الأوليان: الكتابة في دائرة، واسم السورة في لوحة فوقها"""
    p, src, lines, ayahs, out = job
    lum, col = load(src, p)
    lab, n = ndimage.label(~col & (lum > 200))
    circ = None
    for i, sl in enumerate(ndimage.find_objects(lab)):
        hh, ww = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if 660 <= ww <= 740 and 660 <= hh <= 740:
            circ = (i + 1, sl)
    if circ is None:
        raise ValueError('the circle of the opening page not found')
    ci, sl = circ
    cy0, cy1, cx0, cx1 = sl[0].start, sl[0].stop, sl[1].start, sl[1].stop
    top = cy0 - 330
    lum2, col2 = lum[top:cy1, cx0:cx1], col[top:cy1, cx0:cx1]
    h, w = lum2.shape
    ink = np.clip((170 - lum2) * 255 // 110, 0, 255).astype(np.int32)
    ink[ndimage.binary_dilation(col2, iterations=1)] = 0
    inside = ndimage.binary_erosion(ndimage.binary_fill_holes(lab[top:cy1, cx0:cx1] == ci), iterations=6)
    # الاسم: أكبر لوحة رمادية فوق الدائرة
    name = name_ink(lum2, col2, ink, 0, 290)
    ys = np.nonzero((name > 60).any(1))[0]
    if len(ys) == 0:
        raise ValueError('the surah name of the opening page not found')
    keep = np.zeros_like(ink)
    keep[inside] = ink[inside]
    keep[0:290] = name
    ink = keep
    off = cy0 - top
    first, ends = want(lines)
    nw = sum(1 for l in lines if l and l[0] == 'w')
    slots = [(float(ys[0]), float(ys[-1] + 1), 's'), (off + OPEN_FIRST - OPEN_LINE, off + OPEN_FIRST, 'b')]
    slots += [(off + OPEN_FIRST + k * OPEN_LINE, off + OPEN_FIRST + (k + 1) * OPEN_LINE, 'w') for k in range(nw)]
    lm = np.where(inside, lum2, 255)
    marks = find_marks(lm, col2, [(0, off + OPEN_FIRST)])
    if len(marks) != ends:
        raise ValueError('marks %d, ayah ends %d' % (len(marks), ends))
    by = {}
    for m in marks:
        cy = (m[0][1] + m[0][3]) / 2
        k = 2 + min(nw - 1, max(0, int((cy - off - OPEN_FIRST) // OPEN_LINE)))
        by.setdefault(k, []).append(m)
    for k in by:
        by[k].sort(key=lambda m: -m[0][0])
    mark_a = split_marks(ink, marks)
    out_a, hs = walk(slots, by, ink > 60, w, first, ayahs, U * OPEN_SCALE)
    return finish(p, out, ink, mark_a, out_a, hs, U * OPEN_SCALE)


def main():
    src, book, out = sys.argv[1], sys.argv[2], sys.argv[3]
    spec = sys.argv[4] if len(sys.argv) > 4 else '1-604'
    todo = []
    for part in spec.split(','):
        a, _, b = part.partition('-')
        todo += list(range(int(a), int(b or a) + 1))
    j = json.load(gzip.open(book, 'rt', encoding='utf-8'))
    os.makedirs(os.path.join(out, 't'), exist_ok=True)
    os.makedirs(os.path.join(out, 'm'), exist_ok=True)
    pages, size, ts, ms, bad = {}, None, 0, 0, {}
    with ProcessPoolExecutor(max_workers=int(os.environ.get('JOBS', '2'))) as ex:
        for p, meta, sz, t, m, err in ex.map(page, [(p, src, j['p'][p - 1], j['a'], out) for p in todo], chunksize=4):
            if err:
                bad[p] = err
                continue
            pages[p], ts, ms = meta, ts + t, ms + m
            if p > 2:
                size = sz
    for p in sorted(bad):
        print('NOT MADE page', p, '|', bad[p])
    if not pages:
        sys.exit('no page made')
    # حيث تقع الكتابة في الصفحة التامة: به تُضبط الصفحات كلها على عرض واحد
    full = [pages[p]['bb'] for p in pages if p > 2 and len(set(r for x in pages[p]['a'] for r in x[4][1::4])) >= 13] or [pages[p]['bb'] for p in pages]
    pick = lambda vals, q: sorted(vals)[min(len(vals) - 1, max(0, int(round(q * (len(vals) - 1)))))]
    box = [pick([b[0] for b in full], 0.02), pick([b[1] for b in full], 0.02), pick([b[2] for b in full], 0.98), pick([b[3] for b in full], 0.98)]
    size = size or (W, 0)
    idx = {'v': 1, 'w': size[0], 'h': size[1], 'n': len(pages), 'box': box,
           'src': 'King Fahd Glorious Quran Printing Complex: the mushaf of this reading as the Complex printed it (page images)',
           'p': [pages.get(p) for p in range(1, 605)]}
    with gzip.open(os.path.join(out, 'index.json.gz'), 'wt', encoding='utf-8', compresslevel=9) as f:
        json.dump(idx, f, ensure_ascii=False, separators=(',', ':'))
    print('pages', len(pages), 'of', len(todo), '| ayah entries', sum(len(pages[p]['a']) for p in pages), '| picture', size, '| box', box,
          '| text %.1f MB, marks %.1f MB' % (ts / 1048576, ms / 1048576), '| index %d KB' % (os.path.getsize(os.path.join(out, 'index.json.gz')) // 1024),
          '| not made:', sorted(bad) or 'none')


if __name__ == '__main__':
    main()
