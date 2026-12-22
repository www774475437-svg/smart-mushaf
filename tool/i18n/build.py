"""لغات واجهة «تبيان القرآن»: يبني مصدر محرّك الترجمة (tool/i18n/src) وقائمة اللغات للتطبيق.

العربية والإنجليزية مضمَّنتان في التطبيق (lib/services/tr.dart و tr_en.dart). باقي اللغات (tool/i18n/langs.tsv)
يترجمها محرّك الترجمة نفسه الذي يخدم «القرآن كروما» (quran-align: /i18n/tibyan/…)، يقرأ هذا المصدر من GitHub،
وينزّل التطبيق حزمة لغة الشخص وحدها، فلا يكبر حجم التطبيق. ما لم يُترجم بعد يظهر بالإنجليزية.

القاعدة: القوائم تُزاد من آخرها فقط (master.tsv و keys.tsv)، ولا يُغيَّر ترتيبها ولا rev، لأن المحرّك يكمل
من حيث وقف؛ تغيير الترتيب أو rev يعيد ترجمة كل شيء لكل اللغات.

التشغيل:  python3 tool/i18n/build.py        (يكتب src و master.tsv و lib/services/lang_list.dart)
          python3 tool/i18n/build.py check  (لا يكتب؛ يخرج بخطأ إن كان في الواجهة نص لم يدخل المصدر)
"""
import json
import os
import re
import sys

D = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(D, '..', '..'))
LIB = os.path.join(ROOT, 'lib')
SIZE = 40
CHECK = 'check' in sys.argv[1:]


def fnv(s):
    """FNV-1a على وحدات UTF-16 بالأساس 36، كما في lib/services/lang_pack.dart تماماً"""
    h = 0x811c9dc5
    b = s.encode('utf-16-le')
    for i in range(0, len(b), 2):
        h ^= b[i] | (b[i + 1] << 8)
        h = (h * 0x01000193) & 0xffffffff
    d = '0123456789abcdefghijklmnopqrstuvwxyz'
    o = ''
    while True:
        o = d[h % 36] + o
        h //= 36
        if not h:
            break
    return o


ESC = {'n': '\n', 't': '\t', 'r': '\r', '\\': '\\', "'": "'", '"': '"', '$': '$'}


def dart_string(src, i):
    """يقرأ نص Dart يبدأ عند i (علامة ' أو " أو r قبلهما)؛ يعيد (النص، ما بعده)"""
    raw = src[i] == 'r'
    if raw:
        i += 1
    q = src[i]
    i += 1
    out = []
    while src[i] != q:
        c = src[i]
        if c == '\\' and not raw:
            n = src[i + 1]
            if n == 'u':
                if src[i + 2] == '{':
                    j = src.index('}', i)
                    out.append(chr(int(src[i + 3:j], 16)))
                    i = j + 1
                else:
                    out.append(chr(int(src[i + 2:i + 6], 16)))
                    i += 6
                continue
            out.append(ESC.get(n, n))
            i += 2
            continue
        out.append(c)
        i += 1
    return ''.join(out), i + 1


def dart_map(path, name):
    """أزواج (المفتاح، القيمة) من خريطة نصوص ثابتة في ملف Dart؛ النصوص المتجاورة تُضم"""
    src = open(path, encoding='utf-8').read()
    i = src.index(name + ' = {') + len(name) + 4
    pairs, key, cur, depth = [], None, [], 0
    while True:
        c = src[i]
        if c.isspace():
            i += 1
        elif src.startswith('//', i):
            i = src.index('\n', i)
        elif src.startswith('/*', i):
            i = src.index('*/', i) + 2
        elif c in '\'"' or (c == 'r' and src[i + 1] in '\'"'):
            s, i = dart_string(src, i)
            cur.append(s)
        elif c == ':':
            key, cur = ''.join(cur), []
            i += 1
        elif c == ',' or c == '}':
            if key is not None:
                pairs.append((key, ''.join(cur)))
            key, cur = None, []
            i += 1
            if c == '}':
                return pairs
        else:
            raise SystemExit('%s: unexpected %r in %s near %r' % (path, c, name, src[i - 30:i + 30]))


def used_keys():
    """النصوص الثابتة التي تمر على tr(…) في كود التطبيق، مع أول ملف وردت فيه"""
    seen = {}
    pat = re.compile(r"\btr\(\s*(r?['\"])")
    for base, _, files in os.walk(LIB):
        for f in sorted(files):
            if not f.endswith('.dart'):
                continue
            p = os.path.join(base, f)
            src = open(p, encoding='utf-8').read()
            for m in pat.finditer(src):
                i = m.start(1)
                parts = []
                try:
                    while True:
                        s, i = dart_string(src, i)
                        parts.append(s)
                        j = i
                        while src[j].isspace():
                            j += 1
                        if src[j] in '\'"':  # نصوص متجاورة
                            i = j
                            continue
                        break
                except (IndexError, ValueError):
                    continue
                if src[j] not in ',)':
                    continue  # نص مركّب (… + …): ليس مفتاحاً ثابتاً
                s = ''.join(parts)
                if '$' in s and re.search(r'\$[A-Za-z_{]', s):
                    continue  # فيه متغيّر: ليس مفتاحاً ثابتاً
                seen.setdefault(s, os.path.relpath(p, ROOT))
    return seen


def read_tsv(name, cols):
    p = os.path.join(D, name)
    if not os.path.exists(p):
        return []
    rows = []
    for l in open(p, encoding='utf-8'):
        l = l.rstrip('\n')
        if l and not l.startswith('#'):
            r = [x.replace('\\n', '\n').replace('\\t', '\t') for x in l.split('\t')]
            rows.append(r + [''] * (cols - len(r)))
    return rows


def write_tsv(name, head, rows):
    with open(os.path.join(D, name), 'w', encoding='utf-8') as f:
        f.write(head)
        for r in rows:
            f.write('\t'.join(x.replace('\n', '\\n').replace('\t', '\\t') for x in r) + '\n')


def main():
    en = {}
    for path, name in ((os.path.join(LIB, 'services', 'tr_en.dart'), 'kEnMore'), (os.path.join(LIB, 'services', 'tr.dart'), '_en')):
        for k, v in dart_map(path, name):
            en[k] = v  # خريطة tr.dart هي التي تسبق في التطبيق، فتُقرأ أخيراً
    master = read_tsv('master.tsv', 2)
    have = {r[0]: i for i, r in enumerate(master)}
    added = 0
    for ar, e in en.items():
        if ar in have:
            master[have[ar]][1] = e  # تصحيح الإنجليزية لا يعيد الترجمة
        elif ar.strip() and e.strip():
            have[ar] = len(master)
            master.append([ar, e])
            added += 1
    used = used_keys()
    arabic = re.compile(r'[\u0600-\u06ff]')
    missing = sorted((k, f) for k, f in used.items() if k not in en and arabic.search(k))
    # ما في الكود بلا إنجليزية: يدخل المصدر بالعربية وحدها، ويترجمه المحرّك إلى الإنجليزية أيضاً (حزمة en للناقص فقط)
    for k, _ in missing:
        if k not in have:
            have[k] = len(master)
            master.append([k, ''])
            added += 1
    ids = [fnv(r[0]) for r in master]
    assert len(set(ids)) == len(ids), 'تصادم في البصمة'
    # فهرس ما ينقصه الإنجليزية: يُزاد من آخره فقط (المحرّك يمشي عليه بمؤشّر)، ولو أُضيفت إنجليزيته لاحقاً في التطبيق
    mp = os.path.join(D, 'en_miss.txt')
    en_miss = [int(x) for x in open(mp, encoding='utf-8').read().split()] if os.path.exists(mp) else []
    seen_miss = set(en_miss)
    en_miss += [i for i, r in enumerate(master) if not r[1] and i not in seen_miss]

    langs = [l.rstrip('\n').split('\t') for l in open(os.path.join(D, 'langs.tsv'), encoding='utf-8') if l.strip() and not l.startswith('#')]
    assert all(len(m) >= 5 for m in langs) and len(set(m[0] for m in langs)) == len(langs)
    assert not {'ar', 'en', 'he'} & set(m[0] for m in langs)

    keys = read_tsv('keys.tsv', 4)  # نصوص صفحة المتجر وعناوين صورها: المعرّف، الإنجليزية، العربية، أقصى طول
    assert len(set(k[0] for k in keys)) == len(keys)

    print('texts %d (+%d new) | store keys %d | langs %d | used in code %d | in code without English %d'
          % (len(master), added, len(keys), len(langs), len(used), len(missing)))
    if '-v' in sys.argv:
        for k, f in missing:
            print('  no English:', f, '|', k[:70].replace('\n', ' '))
    if CHECK:
        sys.exit(1 if added else 0)

    write_tsv('master.tsv', '# نصوص الواجهة: العربية ثم الإنجليزية. يكتبه build.py ويزيد من آخره فقط. لا يُعاد ترتيبه.\n', master)
    src = os.path.join(D, 'src')
    os.makedirs(src, exist_ok=True)
    for f in os.listdir(src):
        os.remove(os.path.join(src, f))
    open(mp, 'w', encoding='utf-8').write('\n'.join(str(i) for i in en_miss) + '\n')

    def dump(name, obj):
        open(os.path.join(src, name), 'w', encoding='utf-8').write(json.dumps(obj, ensure_ascii=False, separators=(',', ':')))

    app_items = [[i, r[1], r[0]] for i, r in zip(ids, master)]
    key_items = [[k[0], k[1], k[2]] + ([int(k[3])] if k[3] else []) for k in keys]
    for name, items in (('app', app_items), ('keys', key_items)):
        for c in range(0, len(items), SIZE):
            dump('%s-%d.json' % (name, c // SIZE), items[c:c + SIZE])
    dump('index.json', {
        'rev': 1, 'size': SIZE, 'app': 'Tibyan Al-Quran',
        'about': 'a Quran app for Muslims: the mushaf page by page exactly like the printed Madinah mushaf, tafsir and translations '
                 'under every ayah, recitations by many reciters with the recited word lit up, memorization with voice checking of '
                 'the recitation (tasmee), daily portion and khatmah plans, adhkar and duas, prayer times and qiblah, and a library of '
                 'Islamic books.',
        'rule1': 'Write what a native speaker expects on a button, a title or a short hint in a well-made mobile app: natural, short, '
                 'correct. Not word for word. Keep the respectful tone of a Quran app.',
        # APP=0 في البيئة: نصوص المتجر وحدها أولاً لكل اللغات (دقائق)، ثم يُعاد البناء بلا APP فيكمل المحرّك نصوص الواجهة
        'streams': {'keys': len(key_items), 'app': 0 if os.environ.get('APP') == '0' else len(app_items)},
        # الإنجليزية أولاً: يُترجم لها ما ينقصها فقط (miss-app-en.json)، والباقي مضمَّن في التطبيق
        'langs': [['en', 'English']] + [[m[0], m[4]] for m in langs],
        'todo': {'en': {'app': 0 if os.environ.get('APP') == '0' else len(en_miss), 'keys': 0}}})
    dump('miss-app-en.json', en_miss)
    dump('miss-keys-en.json', [])

    rtl = sorted(m[0] for m in langs if m[2] == 'rtl')
    with open(os.path.join(LIB, 'services', 'lang_list.dart'), 'w', encoding='utf-8') as f:
        f.write('// مولَّد من tool/i18n/langs.tsv بـ tool/i18n/build.py — لا تعدّله باليد.\n\n')
        f.write('/// لغات الواجهة التي لها حزمة تُنزَّل (غير العربية والإنجليزية المضمَّنتين): الرمز ← الاسم بلغة أهلها.\n')
        f.write('const Map<String, String> kPackLangs = {\n')
        for m in langs:
            f.write("  '%s': '%s',\n" % (m[0], m[1].replace("'", "\\'")))
        f.write('};\n\n/// ما يُكتب منها من اليمين إلى اليسار.\n')
        f.write('const Set<String> kPackRtl = {%s};\n' % ', '.join("'%s'" % c for c in rtl))
    print('src files', len(os.listdir(src)), '| app chunks', -(-len(app_items) // SIZE), '| keys chunks', -(-len(key_items) // SIZE))


if __name__ == '__main__':
    main()
