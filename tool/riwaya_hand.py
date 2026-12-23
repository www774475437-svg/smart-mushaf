"""صفحات مصاحف الروايات بخط اليد (عثمان طه)، كما طبعها مجمع الملك فهد: ورش وقالون وشعبة والدوري.

المصدر: ملفات «المصحف الرقمي» التي نشرها المجمع لأعمال الطباعة والبرمجيات (Adobe Illustrator)، محوّلة إلى SVG
مع مواضع الآيات في مشروع quran-ws/quran-svg (طبقة المواضع برخصة CC BY 4.0). المجمع يأذن باستعمال نسخته الرقمية
في المواقع والبرمجيات. هنا تُصنع من كل صفحة صورتان شفافتان يلوّنهما التطبيق بلون الصفحة التي يقرأ عليها القارئ:
  t/NNN.webp  كتابة الصفحة (اسم السورة والبسملة والآيات)
  m/NNN.webp  علامات أواخر الآيات وأرقامها
ومعهما index.json.gz: لكل صفحة إطارها (vb)، وحدود حبرها (bb)، وآياتها: [السورة، الآية، مركز العلامة x y، مستطيلات سطورها].

  python3 tool/riwaya_hand.py <مجلد kfqc للرواية> <المخرج> [من-إلى أو أرقام بينها فاصلة]
البيئة: W عرض الصورة بالبكسل (960)، LEVELS درجات الشفافية (6)، JOBS.
"""
import gzip, io, json, os, re, subprocess, sys
from concurrent.futures import ProcessPoolExecutor

from PIL import Image

W = int(os.environ.get('W', '960'))
LEVELS = max(2, int(os.environ.get('LEVELS', '6')))
# ارتفاع السطر في صفحات المصحف ذات الخمسة عشر سطراً (بوحدات الصفحة): به تُعدّ سطور المستطيل الطويل
PITCH = 35.6
# أجزاء السطر الواحد قد تختلف بداياتها شعرة: ما تقارب دون هذا فهو سطر واحد
SAME_LINE = 8


def group_end(svg, start):
    """نهاية المجموعة <g> التي تبدأ عند start"""
    depth = 0
    for m in re.finditer(r'<g\b[^>]*>|</g>', svg[start:]):
        t = m.group(0)
        if t.endswith('/>'):
            # مجموعة فارغة مغلقة في وسمها
            if depth == 0:
                return start + m.end()
            continue
        depth += 1 if t.startswith('<g') else -1
        if depth == 0:
            return start + m.end()
    raise ValueError('group not closed: %d <g, %d </g>, ids %s' % (
        len(re.findall(r'<g\b', svg)), svg.count('</g>'), re.findall(r'<g\b[^>]*\bid="([^"]+)"', svg)[:8]))


def split(svg):
    """الصفحة بلا علاماتها، والعلامات وحدها"""
    i = svg.index('<g id="ayah_markers"')
    j = group_end(svg, i)
    k = svg.index('<g id="content"')
    e = group_end(svg, k)
    return svg[:i] + svg[j:], svg[:k] + svg[e:]


def render(svg):
    p = subprocess.run(['rsvg-convert', '-w', str(W), '-f', 'png'], input=svg.encode('utf-8'), capture_output=True)
    if p.returncode:
        raise RuntimeError(p.stderr.decode('utf-8', 'replace')[:300])
    return Image.open(io.BytesIO(p.stdout)).convert('RGBA').getchannel('A')


def save(a, path):
    step = 255 / (LEVELS - 1)
    a = a.point(lambda v: int(round(round(v / step) * step)))
    z = Image.new('L', a.size, 0)
    Image.merge('RGBA', (z, z, z, a)).save(path, 'WEBP', lossless=True, quality=90, method=4)


def nums(t):
    return [float(x) for x in re.findall(r'-?\d+(?:\.\d+)?', t)]


def rects_of(polygon):
    """مستطيلات سطور الآية. الصفحات من 3: مسار، كل سطر فيه مستطيل. الصفحتان الأوليان: نقاط درج واحد."""
    polygon = polygon.strip()
    out = []
    if polygon.startswith('M'):
        for sub in polygon.split('Z'):
            n = nums(sub)
            if len(n) >= 6:
                xs, ys = n[0::2], n[1::2]
                out.append([min(xs), min(ys), max(xs), max(ys)])
        return out
    n = nums(polygon)
    pts = list(zip(n[0::2], n[1::2]))
    ys = sorted(set(round(y, 2) for _, y in pts))
    for y1, y2 in zip(ys, ys[1:]):
        if y2 - y1 < 3:
            continue
        mid, xs = (y1 + y2) / 2, []
        for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
            if (ay <= mid < by) or (by <= mid < ay):
                xs.append(ax + (bx - ax) * (mid - ay) / (by - ay))
        if len(xs) >= 2:
            out.append([min(xs), y1, max(xs), y2])
    return out


def one(job):
    """صفحة واحدة. الصفحة التي يتعذّر صنعها تُذكر بسببها ولا تُوقف غيرها: يرسمها التطبيق بخط الحاسوب."""
    try:
        return _one(job) + (None,)
    except Exception as e:  # noqa: BLE001
        return job[2], None, None, 0, 0, '%s: %s' % (type(e).__name__, str(e)[:300])


def _one(job):
    src, out, p = job
    name = '%03d' % p
    svg = open(os.path.join(src, 'svg', name + '.svg'), encoding='utf-8').read()
    vb = nums(re.search(r'viewBox="([^"]+)"', svg).group(1))
    text, marks = split(svg)
    at, am = render(text), render(marks)
    save(at, os.path.join(out, 't', name + '.webp'))
    save(am, os.path.join(out, 'm', name + '.webp'))
    k = W / vb[2]
    box = at.point(lambda v: 255 if v > 24 else 0).getbbox() or (0, 0, at.width, at.height)
    bb = [round(vb[0] + box[0] / k, 2), round(vb[1] + box[1] / k, 2), round(vb[0] + box[2] / k, 2), round(vb[1] + box[3] / k, 2)]
    raw = [(a, rects_of(a['polygon'])) for a in json.load(open(os.path.join(src, 'json', name + '.json'), encoding='utf-8'))]
    # سطران متتاليان كلاهما من آية واحدة يأتيان مستطيلاً واحداً طويلاً: يُقسم على سطوره، فلكل سطر مستطيله
    # في الصفحتين الأوليين السطور أقصر، فتُقاس بسطورهما. وفي غيرهما ارتفاع السطر معلوم: القياس بسطور الصفحة
    # نفسها يخطئ في الصفحة التي تملؤها آية طويلة واحدة
    hs = sorted(r[3] - r[1] for _, rs in raw for r in rs if r[3] - r[1] <= 50)
    base = (hs[len(hs) // 2] if hs else 550 / 15) if p <= 2 else PITCH
    ay = []
    for a, rs in raw:
        flat = []
        for x1, y1, x2, y2 in rs:
            n = max(1, round((y2 - y1) / base))
            for i in range(n):
                flat += [x1, y1 + (y2 - y1) * i / n, x2, y1 + (y2 - y1) * (i + 1) / n]
        # الآية التي تكمل في الصفحة التالية لا علامة لها في هذه الصفحة
        mx, my = a.get('x'), a.get('y')
        ay.append([a['surahNumber'], a['ayahNumber'], None if mx is None else round(mx, 2), None if my is None else round(my, 2),
                   [round(v, 2) for v in flat]])
    return p, {'vb': vb, 'bb': bb, 'a': ay}, at.size, os.path.getsize(os.path.join(out, 't', name + '.webp')), os.path.getsize(os.path.join(out, 'm', name + '.webp'))


def main():
    src, out = sys.argv[1], sys.argv[2]
    spec = sys.argv[3] if len(sys.argv) > 3 else '1-604'
    want = []
    for part in spec.split(','):
        a, _, b = part.partition('-')
        want += list(range(int(a), int(b or a) + 1))
    os.makedirs(os.path.join(out, 't'), exist_ok=True)
    os.makedirs(os.path.join(out, 'm'), exist_ok=True)
    pages, size, ts, ms, bad = {}, None, 0, 0, {}
    with ProcessPoolExecutor(max_workers=int(os.environ.get('JOBS', '4'))) as ex:
        for p, meta, sz, t, m, err in ex.map(one, [(src, out, p) for p in want], chunksize=4):
            if err:
                bad[p] = err
                for d in ('t', 'm'):
                    f = os.path.join(out, d, '%03d.webp' % p)
                    if os.path.exists(f):
                        os.remove(f)
                continue
            pages[p], size, ts, ms = meta, sz, ts + t, ms + m
    for p in sorted(bad):
        print('NOT MADE page', p, '|', bad[p])
    if not pages or len(bad) > max(12, len(want) // 20):
        sys.exit('too many pages not made: %d of %d' % (len(bad), len(want)))
    n = sum(len(pages[p]['a']) for p in pages)
    lines = {}
    for p in pages:
        tops = sorted(x[4][i + 1] for x in pages[p]['a'] for i in range(0, len(x[4]), 4))
        cnt, first = 0, None
        for t in tops:
            if first is None or t - first >= SAME_LINE:
                cnt, first = cnt + 1, t
        lines[p] = cnt
    odd = [p for p in pages if p > 2 and not 1 <= lines[p] <= 15]
    # مستطيل الكتابة في الصفحات كلها (غير الصفحتين الأوليين): به يملأ التطبيق عرض الصفحة بالكتابة لا بهامشها
    full = [pages[p]['bb'] for p in pages if p > 2 and lines[p] >= 13] or [pages[p]['bb'] for p in pages]
    pick = lambda vals, q: sorted(vals)[min(len(vals) - 1, max(0, int(round(q * (len(vals) - 1)))))]
    box = [pick([b[0] for b in full], 0.02), pick([b[1] for b in full], 0.02), pick([b[2] for b in full], 0.98), pick([b[3] for b in full], 0.98)]
    idx = {'v': 1, 'w': size[0], 'h': size[1], 'n': len(pages), 'box': box,
           'src': 'King Fahd Glorious Quran Printing Complex digital mushaf; SVG and ayah positions: quran-ws/quran-svg (CC BY 4.0)',
           'p': [pages.get(p) for p in range(1, 605)]}
    with gzip.open(os.path.join(out, 'index.json.gz'), 'wt', encoding='utf-8', compresslevel=9) as f:
        json.dump(idx, f, ensure_ascii=False, separators=(',', ':'))
    print('pages', len(pages), '| ayahs', n, '| picture', size, '| box', box, '| text %.1f MB, marks %.1f MB' % (ts / 1048576, ms / 1048576),
          '| index %d KB' % (os.path.getsize(os.path.join(out, 'index.json.gz')) // 1024), '| pages with odd line count:', odd or 'none',
          '| not made:', sorted(bad) or 'none')


if __name__ == '__main__':
    main()
