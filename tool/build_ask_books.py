"""The books «اسأل تبيان» searches without the reader downloading any of them (asked 2027-01-01).

  python3 tool/build_ask_books.py <raw turath jsons> <library books dir> <out dir>

Writes <out>/books/<id>.json.gz for the new books (as tool/fetch_books.py does: the author's own words, no footnotes of
today's editors), the library's index with them in it, and <out>/q/: the pages in parts of 40, a dictionary in parts of
80 entries, and an index of words in 256 small parts. A question brings a few of these parts (some KB each), never a book.
The cutting of words here (norm, stem, shard) is the same as in lib/services/ask_books.dart: change both or none."""
import collections, gzip, json, os, re, shutil, sys

AUTHOR = 'شمس الدين ابن قيم الجوزية (ت ٧٥١هـ)'
NEW = [  # id, raw file, title on the shelf
    ('qayyim_aqsam', 'aqsam', 'التبيان في أقسام القرآن'),
    ('qayyim_fawaid', 'fawaid', 'الفوائد'),
    ('qayyim_dawaa', 'dawaa', 'الداء والدواء (الجواب الكافي)'),
    ('qayyim_uddat', 'uddat', 'عدة الصابرين وذخيرة الشاكرين'),
    ('qayyim_tariq', 'tariq', 'طريق الهجرتين وباب السعادتين'),
    ('qayyim_ighatha', 'ighatha', 'إغاثة اللهفان من مصايد الشيطان'),
    ('qayyim_miftah', 'miftah', 'مفتاح دار السعادة'),
    ('qayyim_badai', 'badai', 'بدائع الفوائد'),
]
# what the assistant searches besides them, and the short name it gives each
OLD = [('bukhari', 'صحيح البخاري', 'البخاري'), ('muslim2', 'صحيح مسلم', 'مسلم'), ('riyad2', 'رياض الصالحين', 'النووي'),
       ('tibyan', 'التبيان في آداب حملة القرآن', 'النووي'), ('akhlaq', 'أخلاق أهل القرآن', 'الآجري'), ('fadail_abuubayd', 'فضائل القرآن', 'أبو عبيد')]
PART, ENT, SHARDS = 40, 80, 256
PACK = 'askq1'  # a new name with every rebuild that changes the parts: phones keep the list of the old one

def norm(s):
    o = []
    for ch in s:
        r = ord(ch)
        if 0x64B <= r <= 0x65F or r == 0x670 or 0x6D6 <= r <= 0x6ED or r == 0x640: continue
        o.append({0x623: 'ا', 0x625: 'ا', 0x622: 'ا', 0x671: 'ا', 0x649: 'ي', 0x626: 'ي', 0x629: 'ه', 0x624: 'و'}.get(r, ch))
    return ''.join(o)

WORD = re.compile('[\u0621-\u063A\u0641-\u064A]+')
STOP = set('من في على علي الى الي عن ان لا ما هو هي هذا هذه ذلك تلك الذي التي الذين كان كانت قال قالت قد ثم او ام لم لن اذا اذ كل بل له لها لهم به بها بهم فيه فيها منه منها عليه عليها عنه الله تعالي رسول النبي وهو وهي وان ولا وما ومن وفي وقال فان فلا فقال يا كما حتي بين بعد قبل عند مع غير ابن ابي ابو بن انه انها وقد ولم اي ايضا نحو ليس هل كيف لماذا ماذا'.split())

def stem(w):
    for p in ('وال', 'فال', 'بال', 'كال'):
        if len(w) >= 6 and w.startswith(p):
            w = w[3:]; break
    else:
        if len(w) >= 5 and (w.startswith('ال') or w.startswith('لل')): w = w[2:]
        elif len(w) >= 5 and w[0] == 'و': w = w[1:]
    for x in ('ها', 'ان', 'ات', 'ون', 'ين', 'يه', 'هم', 'وا', 'نا', 'كم'):
        if len(w) >= 5 and w.endswith(x):
            w = w[:-2]; break
    if len(w) >= 4 and w[-1] in 'هي': w = w[:-1]
    return w

def shard(w):
    h = 0
    for ch in w: h = (h * 31 + ord(ch)) & 0xFFFFFF
    return h % SHARDS

def plain(s):
    if '<' not in s: return s
    s = re.sub(r'\|?<img\b[^>]*>\|?', '', s); s = re.sub(r'<hr\s*/?>', '\n', s)
    s = re.sub(r'</?(?:span|a|p|hadeeth)\b[^>]*>|<hadeeth-\d+>', '', s)
    s = re.sub(r' +([،؛:.])', r'\1', s); s = re.sub(r'[ \t]{2,}', ' ', s)
    return re.sub(r' *\n *', '\n', s)

def heads(d):
    for k, v in d.items():
        if k == 'pages' or not isinstance(v, dict): continue
        for x in v.values():
            if isinstance(x, list) and x and isinstance(x[0], dict) and 'title' in x[0] and 'level' in x[0]: return x
    return []

def info(d):
    return next(x for k, v in d.items() if k != 'pages' and isinstance(v, dict) for x in v.values() if isinstance(x, str) and 'الكتاب:' in x)

def gz(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    b = gzip.compress(json.dumps(obj, ensure_ascii=False, separators=(',', ':')).encode(), 9, mtime=0)
    open(path, 'wb').write(b); return len(b)

def book(raw, title, author):
    pages = [re.sub(r'\n{3,}', '\n\n', re.split(r'\n_{5,}', p.get('text', ''))[0]).strip() for p in raw['pages']]
    vols = [f'{p.get("vol", "")}/{p.get("page", "")}' for p in raw['pages']]
    h = [[x['title'].strip(), x.get('level', 1), max(0, int(x.get('page', 1)) - 1)] for x in heads(raw)]
    # empty leaves at the head (pictures of the manuscript) are no part of the book
    cut = 0
    while cut < len(pages) and (not pages[cut] or 'نموذج مصور' in pages[cut] or 'صورة المخطوط' in pages[cut]): cut += 1
    return {'t': title, 'a': author, 'info': info(raw), 'h': [[a, b, max(0, c - cut)] for a, b, c in h], 'p': pages[cut:], 'v': vols[cut:]}

def main(rawdir, libdir, out):
    shutil.rmtree(out, ignore_errors=True)
    index = json.load(open(f'{libdir}/index.json', encoding='utf-8'))
    index = [b for b in index if not b['id'].startswith('qayyim_') and b['id'] != 'mukhtar']
    books = []
    for bid, f, title in NEW:
        b = book(json.load(open(f'{rawdir}/{f}.json', encoding='utf-8')), title, AUTHOR)
        n = gz(f'{out}/books/{bid}.json.gz', b)
        index.append({'id': bid, 'sec': 'qayyim', 't': title, 'a': AUTHOR, 'pages': len(b['p']), 'heads': len(b['h']), 'kb': n // 1024})
        books.append((bid, title, 'ابن القيم', 'q', b))
    for bid, title, who in OLD:
        books.append((bid, title, who, 'h' if bid in ('bukhari', 'muslim2', 'riyad2') else 'f', json.load(gzip.open(f'{libdir}/{bid}.json.gz', 'rt', encoding='utf-8'))))
    # the dictionary: read as a book by its printed pages, and asked entry by entry
    raw = json.load(open(f'{rawdir}/mukhtar.json', encoding='utf-8'))
    entries, pg, pv, ph, seen = [], [], [], [], '-'
    for p in raw['pages']:
        t = p.get('text', '').strip()
        if p.get('page') != seen: seen = p.get('page'); pg.append(''); pv.append(f'/{seen}' if seen else '')
        m = re.match(r'<span data-type="title"[^>]*>(.*?)</span>(.*)', t, re.S)
        tt = plain(t)
        if m and re.fullmatch(r'(?:[\u0621-\u064Aـ]{1,3} ?){2,6}:? ?', m[1].strip() + ' '):
            root = m[1].strip().rstrip(':').strip()
            entries.append([root, plain(m[2]).strip(), str(seen)]); ph.append([root, 2, len(pg) - 1]); tt = f'{root}: {plain(m[2]).strip()}'
        elif m: ph.append([plain(m[1]).strip(' :'), 1, len(pg) - 1])
        elif entries and t and entries[-1][2] in (str(seen), str((seen or 1) - 1)) and not re.search(r' في [\u0621-\u064A] [\u0621-\u064A]', norm(t)) and len(t) > 60:
            entries[-1][1] += '\n' + tt
        pg[-1] = (pg[-1] + '\n\n' + tt).strip()
    ma = 'زين الدين محمد بن أبي بكر الرازي (ت ٦٦٦هـ)'
    mb = {'t': 'مختار الصحاح', 'a': ma, 'info': info(raw), 'h': ph, 'p': pg, 'v': pv}
    n = gz(f'{out}/books/mukhtar.json.gz', mb)
    index.append({'id': 'mukhtar', 'sec': 'mujam', 't': 'مختار الصحاح', 'a': ma, 'pages': len(pg), 'heads': len(ph), 'kb': n // 1024})
    json.dump(index, open(f'{out}/books/index.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)

    post = [collections.defaultdict(list) for _ in range(SHARDS)]; df = collections.Counter(); meta = []
    for bi, (bid, title, who, kind, b) in enumerate(books):
        pages = [plain(x) for x in b['p']]
        at = collections.defaultdict(list)
        for h in b['h']: at[h[2]].append(h[0])
        carry = collections.Counter()
        for i, t in enumerate(pages):
            c = collections.Counter(stem(w) for w in WORD.findall(norm(t)) if w not in STOP and len(w) > 1)
            for h in at[i]:
                for w in WORD.findall(norm(plain(h))):
                    if w not in STOP and len(w) > 1: c[stem(w)] += 4
            c += carry; carry = collections.Counter()
            # a page that is a chapter's name alone says nothing by itself: what it names counts for the page after it
            rest = re.sub(r'<span data-type="title"[^>]*>.*?</span>', '', b['p'][i], flags=re.S)
            if len(WORD.findall(norm(plain(rest)))) < 6 and i + 1 < len(pages):
                carry = c; continue
            for w, k in c.items():
                if len(w) > 1: post[shard(w)][w].append((bi, i, min(9, k))); df[w] += 1
        for k in range(0, len(pages), PART):
            gz(f'{out}/q/pg/{bid}/{k // PART}.json.gz', {'p': pages[k:k + PART], 'v': b['v'][k:k + PART]})
        meta.append({'id': bid, 't': title, 'a': who, 'k': kind, 'n': len(pages)})
    words = [collections.defaultdict(list) for _ in range(SHARDS)]
    for i, (root, text, _) in enumerate(entries):
        keys = {norm(root).replace(' ', '').replace('ـ', '')}
        for w in re.findall(r'\(([^()]{2,40})\)', text):
            for x in WORD.findall(norm(w)):
                if len(x) > 2: keys.add(x); keys.add(stem(x))
        for w in keys: words[shard(w)][w].append(i)
    for k in range(0, len(entries), ENT): gz(f'{out}/q/dict/{k // ENT}.json.gz', entries[k:k + ENT])
    total = 0
    for s in range(SHARDS):
        t = {}
        for w, l in post[s].items():
            by = collections.defaultdict(list)
            for bi, i, k in l: by[bi].append((i, k))
            o = []
            for bi, ps in by.items():
                last, r = 0, [bi]
                for i, k in ps: r.append((i - last) * 10 + k); last = i
                o.append(r)
            t[w] = o
        total += gz(f'{out}/q/ix/{s}.json.gz', {'t': t, 'w': words[s]})
    json.dump({'v': 1, 'books': meta, 'dict': {'n': len(entries), 't': 'مختار الصحاح', 'a': 'الرازي'}}, open(f'{out}/q/meta.json', 'w', encoding='utf-8'), ensure_ascii=False)
    print('books', len(books), 'entries', len(entries), 'index KB', total // 1024, 'words', len(df))
    # for the store that serves them (Cloudflare): the parts laid end to end in a few files under 3.7 MB, and a list of
    # where each lies, so the app asks for the bytes of a part alone (an HTTP range) and a thousand files need not be kept
    names = sorted(os.path.relpath(os.path.join(d, f), f'{out}/q') for d, _, fs in os.walk(f'{out}/q') for f in fs)
    os.makedirs(f'{out}/pack', exist_ok=True)
    where, buf, n = {}, b'', 0
    def flush():
        nonlocal buf, n
        open(f'{out}/pack/{PACK}.{n}', 'wb').write(buf); buf = b''; n += 1
    for name in names:
        b = open(f'{out}/q/{name}', 'rb').read()
        if len(buf) + len(b) > 3_700_000: flush()
        where[name] = [n, len(buf), len(b)]; buf += b
    flush()
    open(f'{out}/pack/{PACK}.dir', 'wb').write(gzip.compress(json.dumps(where, separators=(',', ':')).encode(), 9, mtime=0))
    print('pack files', n, [os.path.getsize(f'{out}/pack/{f}') for f in sorted(os.listdir(f'{out}/pack'))])

if __name__ == '__main__': main(*sys.argv[1:4])
