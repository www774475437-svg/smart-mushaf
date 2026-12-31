"""نصوص صفحة «تبيان القرآن» في المتاجر بكل لغة (طلبه 2026-12-22: نحو خمسين لغة أو أكثر، تبدأ بالأشهر).

المصدر tool/i18n/keys.tsv: المعرّف، الإنجليزية، العربية، أقصى الطول. والترجمة من محرّك الترجمة:
  https://quran-align.www774475437.workers.dev/i18n/tibyan/<lang>.json   (القطع التي مجراها keys)
ومن tool/world/hand/<lang>.json إن وُجد: نص مكتوب باليد يُقدَّم على ترجمة المحرّك (الحقول نفسها، و caps: {اللقطة: كلامها}).
و«ما الجديد» لكل إصدار من tool/world/whatsnew.json (مكتوب باليد لكل لغة).
الحقل الذي لم يُترجم بعد يبقى بالإنجليزية. اسم التطبيق بكل اللغات غير العربية «Tibyan Al-Quran»، وتحته subtitle بلغة أهلها.

  python3 tool/world/texts.py <out.json> [رموز…]
يكتب {code: {dir, ready, done, total, title, subtitle, promo, keywords, short, full, news, play_news, banner_tag, holy_quran, caps: {shot: words}}}
"""
import json, os, re, sys, time, unicodedata, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(HERE + '/../..')
L = json.load(open(HERE + '/locales.json', encoding='utf-8'))
API = 'https://quran-align.www774475437.workers.dev/i18n/tibyan/'
RTL = {'ar', 'ur', 'fa', 'ps', 'ckb', 'sd', 'ug', 'dv'}
NAME = 'Tibyan Al-Quran'
# في Google يُبحث بكلمات العنوان أولاً: بعد الاسم كلمة الحفظ بلغة أهلها (طلبه 2026-12-30: كلمات مفتاحية مناسبة)، والعنوان كله 30 حرفاً
PLAY_MORE = {'en': 'Hifz & Tasmee', 'fr': 'Mémorisation', 'tr': 'Kuran ezberi', 'id': 'Hafalan Quran', 'ms': 'Hafazan Quran', 'ur': 'حفظ قرآن', 'fa': 'حفظ قرآن',
             'es': 'Memorizar', 'de': 'Koran lernen', 'ru': 'Хифз Корана', 'pt': 'Memorização', 'bn': 'হিফজ কুরআন', 'az': 'Quran əzbəri', 'it': 'Memorizzare',
             'nl': 'Koran leren', 'pl': 'Nauka Koranu', 'sv': 'Koran hifz', 'uk': 'Хіфз Корану', 'hi': 'हिफ़्ज़', 'zh': '古兰经背诵', 'zht': '古蘭經背誦',
             'ja': 'クルアーン暗記', 'ko': '꾸란 암송', 'sq': 'Mëso Kuranin', 'sw': 'Hifadhi Quran', 'fil': 'Hifz Quran', 'kk': 'Құран жаттау', 'ky': 'Куран жаттоо'}


def play_title(c):
    t = NAME + ': ' + PLAY_MORE.get(c, PLAY_MORE['en'])
    return t if len(t) <= 30 else NAME

KEYS = []
for l in open(ROOT + '/tool/i18n/keys.tsv', encoding='utf-8'):
    l = l.rstrip('\n')
    if l and not l.startswith('#'):
        r = [x.replace('\\n', '\n') for x in l.split('\t')]
        KEYS.append((r[0], r[1], r[2], int(r[3])))
last = lambda pre: max((k for k, *_ in KEYS if re.fullmatch(pre + r'_\d+', k)), key=lambda k: int(k.rsplit('_', 1)[1]))
NEWS, PLAY_NEWS = last('news'), last('play_news')
# الكلمات المفتاحية الأحدث (keywords_N تُزاد من آخر القائمة)؛ وما لم يترجمه المحرّك بعد يبقى على ترجمة الكلمات السابقة لا الإنجليزية
KW = max((k for k, *_ in KEYS if re.fullmatch(r'keywords_\d+', k)), key=lambda k: int(k.rsplit('_', 1)[1]), default='keywords')
SHOTS = [a['shot'] for a in json.load(open(ROOT + '/tool/store_art.json', encoding='utf-8'))]
FIELDS = ['subtitle', 'promo', KW, 'short', 'full', NEWS, PLAY_NEWS, 'banner_tag', 'holy_quran'] + ['cap_' + s for s in SHOTS]


# كتابة كل لغة: ترجمة جاءت بحروف لغة أخرى (لاوية بحروف تايلندية، كنادية فيها عربية وهندية) ليست ترجمتها، فلا تُرفع
OWN = {'hi': 'DEVANAGARI', 'mr': 'DEVANAGARI', 'ne': 'DEVANAGARI', 'bn': 'BENGALI', 'as': 'BENGALI', 'gu': 'GUJARATI', 'pa': 'GURMUKHI',
       'ta': 'TAMIL', 'te': 'TELUGU', 'ml': 'MALAYALAM', 'kn': 'KANNADA', 'or': 'ORIYA', 'si': 'SINHALA', 'th': 'THAI', 'lo': 'LAO',
       'km': 'KHMER', 'my': 'MYANMAR', 'ka': 'GEORGIAN', 'hy': 'ARMENIAN', 'el': 'GREEK', 'zh': 'CJK', 'zht': 'CJK',
       'ja': 'CJK HIRAGANA KATAKANA', 'ko': 'HANGUL CJK', 'am': 'ETHIOPIC', 'ti': 'ETHIOPIC', 'dv': 'THAANA',
       'ru': 'CYRILLIC', 'uk': 'CYRILLIC', 'be': 'CYRILLIC', 'bg': 'CYRILLIC', 'sr': 'CYRILLIC', 'mk': 'CYRILLIC', 'kk': 'CYRILLIC',
       'ky': 'CYRILLIC', 'mn': 'CYRILLIC', 'tg': 'CYRILLIC', 'tt': 'CYRILLIC', 'ba': 'CYRILLIC', 'ce': 'CYRILLIC',
       'ur': 'ARABIC', 'fa': 'ARABIC', 'ckb': 'ARABIC', 'ps': 'ARABIC', 'sd': 'ARABIC', 'ug': 'ARABIC'}
SCRIPTS = ('LATIN', 'ARABIC', 'CYRILLIC', 'DEVANAGARI', 'BENGALI', 'GUJARATI', 'GURMUKHI', 'TAMIL', 'TELUGU', 'MALAYALAM', 'KANNADA', 'ORIYA',
           'SINHALA', 'THAI', 'LAO', 'KHMER', 'MYANMAR', 'GEORGIAN', 'ARMENIAN', 'GREEK', 'HANGUL', 'HIRAGANA', 'KATAKANA', 'ETHIOPIC', 'THAANA', 'HEBREW')


def script(ch):
    if ch in '\u0964\u0965':  # الوقفة الهندية تكتبها لغات الهند كلها
        return None
    try:
        n = unicodedata.name(ch)
    except ValueError:
        return None
    for x in SCRIPTS:
        if n.startswith(x):
            return x
    return 'CJK' if n.startswith('CJK') or 'IDEOGRAPH' in n else None


def foreign(code, words):
    """نسبة الحروف التي ليست من كتابة هذه اللغة ولا لاتينية، في كلام صورها وسطرها القصير"""
    own = set(OWN.get(code, 'LATIN').split()) | {'LATIN'}
    all_, bad = 0, 0
    for ch in words:
        x = script(ch)
        if x:
            all_ += 1
            bad += x not in own
    return bad / all_ if all_ else 0.0


def pack(code):
    err = None
    for k in range(4):
        try:
            rq = urllib.request.Request(API + code + '.json', headers={'User-Agent': 'Mozilla/5.0 tibyan-store'})
            t = {}
            for piece in json.load(urllib.request.urlopen(rq, timeout=40)):
                if piece.get('s') == 'keys':
                    t.update(piece.get('t') or {})
            return t
        except Exception as x:
            err = x
            time.sleep(3 + 3 * k)
    print('pack NOT read', code, str(err)[:80])
    return {}


def main():
    out, want = sys.argv[1], sys.argv[2:]
    # الأشهر أولاً (ترتيب tool/i18n/langs.tsv): المحرّك يقدّم ما طُلب منه بترتيب طلبه، فيُطلب منه بهذا الترتيب
    order = ['ar', 'en'] + [l.split('\t')[0] for l in open(ROOT + '/tool/i18n/langs.tsv', encoding='utf-8') if l.strip() and not l.startswith('#')]
    codes = sorted(set(L['apple'].values()) | set(L['play'].values()), key=lambda c: (order.index(c) if c in order else 999, c))
    if want:
        codes = [c for c in codes if c in want]
    en = {k: e for k, e, a, m in KEYS}
    ar = {k: a for k, e, a, m in KEYS}
    mx = {k: m for k, e, a, m in KEYS}
    T = {}
    for c in codes:
        if c == 'ar':
            src, n = ar, len(FIELDS)
        elif c == 'en':
            src, n = en, len(FIELDS)
        else:
            h, src, n = {}, dict(en), 0
            hand = HERE + '/hand/' + c + '.json'
            if os.path.exists(hand):  # المكتوب باليد يُقدَّم على المحرّك
                hj = json.load(open(hand, encoding='utf-8'))
                for f, v in hj.items():
                    f = {'news': NEWS, 'play_news': PLAY_NEWS}.get(f, f)
                    if f in mx and isinstance(v, str) and v.strip():
                        h[f] = v.strip()
                for sh, v in (hj.get('caps') or {}).items():
                    if v.strip():
                        h['cap_' + sh] = v.strip()
            # ما اكتمل باليد لا يُطلب من المحرّك، فيبقى جهده لما لم يُكتب
            p = {} if all(h.get(f) and len(h[f]) <= mx[f] for f in FIELDS) else pack(c)
            p.update(h)
            for f in FIELDS:
                v = (p.get(f) or (p.get('keywords') if f == KW else '') or '').strip()
                if v and len(v) <= mx[f]:
                    src[f] = v
                    n += 1
        # صورة لم تُترجم كلمتها بعد إلى هذه اللغة تُترك (لا تُكتب بالإنجليزية بين صور لغة أخرى)، والباقي يكفي: عشر صور بكلام أهلها
        caps = {s: (src['cap_' + s] if c in ('ar', 'en') or (p.get('cap_' + s) or '').strip() else '') for s in SHOTS}
        ncap = sum(1 for s in SHOTS if caps[s])
        T[c] = {'dir': 'rtl' if c in RTL else 'ltr', 'done': n, 'total': len(FIELDS),
                # صفحة اللغة تُفتح حين تكتمل نصوصها كلها إلا واحداً أو اثنين، وعناوين صورها العشر الأولى كلها
                # (كلام الصور يُعدّ وحده: صورة جديدة لم تُترجم كلمتها لا تغلق صفحة اللغة، تُترك صورتها حتى تُترجم)
                'ready': (n if c in ('ar', 'en') else sum(1 for f in FIELDS if not f.startswith('cap_') and (p.get(f) or (p.get('keywords') if f == KW else '') or '').strip() and len((p.get(f) or p.get('keywords') or '').strip()) <= mx[f])) >= len([f for f in FIELDS if not f.startswith('cap_')]) - 2 and ncap >= 10,
                'title': 'تبيان القرآن' if c == 'ar' else NAME, 'play_title': '' if c == 'ar' else play_title(c), 'subtitle': src['subtitle'], 'promo': src['promo'],
                'keywords': src[KW], 'short': src['short'], 'full': src['full'], 'news': src[NEWS], 'play_news': src[PLAY_NEWS],
                'banner_tag': src['banner_tag'], 'holy_quran': src['holy_quran'], 'caps': caps}
        if c not in ('ar', 'en') and T[c]['ready']:
            said = ' '.join([T[c]['subtitle'], T[c]['promo'], T[c]['short']] + list(caps.values()))
            twin = next((o for o in T if o not in ('ar', 'en', c) and T[o]['ready']
                         and sum(1 for sh in SHOTS if caps[sh] and T[o]['caps'][sh] == caps[sh]) >= 6), None)
            if foreign(c, said) > 0.005:
                T[c]['ready'] = False
                print('%-4s NOT its own writing: %d%% of its letters are another language\'s' % (c, round(foreign(c, said) * 100)))
            elif twin:
                T[c]['ready'] = False
                print('%-4s NOT its own words: the same as %s' % (c, twin))
        lack = '' if c in ('ar', 'en') else ' '.join('%s%s' % (f, '(%d>%d)' % (len(p[f].strip()), mx[f]) if (p.get(f) or '').strip() else '') for f in FIELDS if not (p.get(f) or '').strip() or len(p[f].strip()) > mx[f])
        print('%-4s %2d/%d %s | %s%s' % (c, n, len(FIELDS), 'ready' if T[c]['ready'] else '-----', T[c]['subtitle'], ' | lacks: ' + lack if lack and n else ''))
    # «ما الجديد» في هذا الإصدار مكتوب باليد لكل لغة (tool/world/whatsnew.json): لا يُذكر فيه إلا ما في الإصدار فعلاً.
    # اللغة التي ليست فيه تأخذ الإنجليزية. العربية لها tool/store/whatsnew.txt
    wn = HERE + '/whatsnew.json'
    wn = json.load(open(wn, encoding='utf-8')) if os.path.exists(wn) else {}
    for c in T:
        v = (wn.get(c) or wn.get('en') or '').strip()
        if c != 'ar' and v:
            T[c]['news'] = v[:4000]
            T[c]['play_news'] = v if len(v) <= 500 else '\n'.join(v.split('\n')[:2] + v.split('\n')[-1:])[:500]
    json.dump(T, open(out, 'w', encoding='utf-8'), ensure_ascii=False)
    try:  # حال محرّك الترجمة: كم استعمل اليوم، وهل ينتظر، وآخر اعتذار
        rq = urllib.request.Request(API + 'status', headers={'User-Agent': 'Mozilla/5.0 tibyan-store'})
        st = json.load(urllib.request.urlopen(rq, timeout=40))
        print('engine:', {k: st.get(k) for k in ('day', 'used', 'perDay', 'waiting', 'model', 'lastErr', 'errs', 'lastBad')})
        lg = st.get('langs') or {}
        print('engine progress (percent of all texts):', ' '.join('%s:%s' % (k, v) for k, v in lg.items() if v)[:1500] or 'none yet')
    except Exception as x:
        print('engine status not read', str(x)[:80])
    ok = [c for c in T if T[c]['ready']]
    print('languages', len(T), '| ready', len(ok))
    print('not ready yet:', ' '.join(c for c in T if c not in ok) or '-')


main()
