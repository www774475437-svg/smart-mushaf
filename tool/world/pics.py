"""صور صفحة المتجر بكل لغة، بتصميم الصور العربية نفسه (tool/store_art.py و tool/play_banner.py) والكلام بلغة أهلها.

  python3 tool/world/pics.py <texts.json> <صور الواجهة العربية> <صور الواجهة الإنجليزية> <المخرج> [رموز…]
لكل لغة جاهزة مجلد <المخرج>/<الرمز>/ فيه phone_01..10.jpg (آيفون)، ipad_01..10.jpg، play_01..08.jpg، fg.jpg (صورة جوجل العريضة).
اللغات المكتوبة من اليمين تأخذ صور الواجهة العربية، والباقي صور الواجهة الإنجليزية. الخط يختاره النظام بحسب اللغة (Noto).
"""
import json, os, subprocess, sys, tempfile, unicodedata
from concurrent.futures import ThreadPoolExecutor

from fontTools.ttLib import TTFont

TEXTS, SRC_AR, SRC_EN, OUT = sys.argv[1:5]
ONLY = sys.argv[5:]
T = json.load(open(TEXTS, encoding='utf-8'))
ROOT = os.path.normpath(os.path.dirname(os.path.abspath(__file__)) + '/../..')
FC = {'zh': 'zh-cn', 'zht': 'zh-tw', 'ckb': 'ku-iq', 'fil': 'fil', 'no': 'nb'}
BCP = {'zh': 'zh-Hans', 'zht': 'zh-Hant', 'no': 'nb'}
ARABIC = {'ur', 'fa', 'ps', 'ckb', 'sd', 'ug'}
AR_FONT = os.environ.get('AR_FONT', '')


_cmaps = {}


def cmap(f, idx):
    """الحروف التي يكتبها هذا الخط"""
    k = (f, str(idx))
    if k not in _cmaps:
        try:
            _cmaps[k] = set(TTFont(f, fontNumber=int(idx), lazy=True).getBestCmap())
        except Exception:
            _cmaps[k] = set()
    return _cmaps[k]


def need(text):
    """حروف النص التي لا بد أن يكتبها الخط (غير الفراغ وعلامات الاتجاه الخفية)"""
    return {ord(c) for c in text if not c.isspace() and unicodedata.category(c) != 'Cf' and not 0xFE00 <= ord(c) <= 0xFE0F}


def fc(*a):
    return subprocess.run(['fc-match', *a], capture_output=True, text=True).stdout


def font(code, text):
    """ملف الخط العريض الذي يكتب كل حروف هذه اللغة فعلاً، ورقمه إن كان في مجموعة خطوط، وما لا يكتبه منها.
    يُجرَّب خط Noto المعتاد أولاً، ثم خطوط النظام مرتّبة بحسب اللغة؛ فلا تخرج صورة فيها مربعات مكان الحروف."""
    want = need(text)
    lang = FC.get(code, code)
    cands = []
    for pat in (['Noto Sans Arabic:bold'] if code in ARABIC else []) + ['Noto Sans:lang=%s:bold' % lang, 'Noto Sans:bold']:
        f, _, i = fc('-f', '%{file}|%{index}', pat).strip().partition('|')
        if f:
            cands.append((f, i or '0'))
    rest = []
    for l in fc('-s', '-f', '%{file}|%{index}|%{family}|%{style}\n', ':lang=%s:bold' % lang).splitlines()[:400]:
        f, i, fam, sty = (l.split('|') + ['', '', ''])[:4]
        if not f or 'Noto' not in fam or 'Bold' not in sty or any(x in fam + sty for x in ('Mono', 'Italic', 'Condensed', 'Display', 'Symbols', 'Emoji')):
            continue
        rest.append((0 if 'Sans' in fam and 'UI' not in fam else 1, len(rest), f, i or '0'))
    cands += [(f, i) for _, _, f, i in sorted(rest)]
    best = None
    for f, i in cands:
        miss = want - cmap(f, i)
        if not miss:
            return f, i, set()
        if best is None or len(miss) < len(best[2]):
            best = (f, i, miss)
    if best and best[0].lower().endswith('.ttf'):
        # خط اللغة ينقصه حروف لاتينية أو علامات (كلمة «Durar»، النقطة الوسطى، علامات التنصيص): تُضاف إليه
        # تلك الحروف وحدها من Noto Sans، فيكتب السطر كله خط واحد
        nf = fc('-f', '%{file}', 'Noto Sans:bold').strip()
        if nf and nf != best[0] and nf.lower().endswith('.ttf') and not (best[2] - cmap(nf, 0)):
            j = joined(code, best[0], nf, best[2])
            if j and not (want - cmap(j, 0)):
                return j, '0', set()
    return best or ('', '0', want)


def joined(code, f, nf, chars):
    """خط اللغة ومعه الحروف الناقصة من الخط اللاتيني، في ملف واحد"""
    try:
        from fontTools import subset
        from fontTools.merge import Merger
        from fontTools.ttLib.scaleUpem import scale_upem
        out = os.path.join(tempfile.gettempdir(), 'store-font-%s.ttf' % code)
        a, b = TTFont(f), TTFont(nf)
        opt = subset.Options()
        opt.layout_features = []
        opt.drop_tables += ['GSUB', 'GPOS', 'GDEF', 'kern', 'DSIG', 'STAT', 'meta']
        opt.notdef_outline = True
        sub = subset.Subsetter(opt)
        sub.populate(unicodes=sorted(chars))
        sub.subset(b)
        if a['head'].unitsPerEm != b['head'].unitsPerEm:
            scale_upem(b, a['head'].unitsPerEm)
        b.save(out + '.b.ttf')
        Merger().merge([f, out + '.b.ttf']).save(out)
        return out
    except Exception as x:
        print(code, 'fonts not joined:', type(x).__name__, str(x)[:120], flush=True)
        return None


def one(code):
    t = T[code]
    src = SRC_AR if t['dir'] == 'rtl' else SRC_EN
    out = os.path.join(OUT, code)
    words = ' '.join(list(t['caps'].values()) + [t['holy_quran'], t['banner_tag']])
    f, idx, miss = font(code, words)
    if miss:  # لا خط يكتب حروفها كلها: لا تُصنع صورها (تُذكر في التقرير) خيرٌ من مربعات مكان الحروف
        print(code, 0, 'pictures: NO FONT for', ''.join(chr(x) for x in sorted(miss))[:40], '| best', os.path.basename(f), flush=True)
        return code, 0, [('font', 'no font writes: ' + ' '.join('U+%04X' % x for x in sorted(miss))[:200])]
    os.makedirs(out, exist_ok=True)
    nf = fc('-f', '%{file}', 'Noto Sans:bold').strip()  # اسم التطبيق بالحرف اللاتيني دائماً
    tj = tempfile.NamedTemporaryFile('w', suffix='.json', delete=False, encoding='utf-8')
    json.dump(t['caps'], tj, ensure_ascii=False)
    tj.close()
    env = dict(os.environ, TITLES=tj.name, DIRN=t['dir'], LNG=BCP.get(code, code), BOLD=f, FIDX=idx, EXT='jpg')
    log = []
    for pre, w, h, sub in (('phone_', 1290, 2796, ''), ('ipad_', 2048, 2732, ''), ('phone_', 1080, 2160, 'play')):
        o = os.path.join(out, sub) if sub else out
        r = subprocess.run([sys.executable, 'tool/store_art.py', src, o, pre, str(w), str(h)], cwd=ROOT,
                           env=dict(env, MAX='8') if sub else env, capture_output=True, text=True)
        if r.returncode:
            log.append((pre + sub, (r.stderr or r.stdout)[-300:]))
    play = os.path.join(out, 'play')
    if os.path.isdir(play):
        for x in sorted(os.listdir(play)):
            os.replace(os.path.join(play, x), os.path.join(out, x.replace('phone_', 'play_')))
        os.rmdir(play)
    r = subprocess.run([sys.executable, 'tool/play_banner.py', src, os.path.join(out, 'fg.jpg')], cwd=ROOT, capture_output=True, text=True,
                       env=dict(env, NAME=t['title'], LINE1=t['holy_quran'], TAG=t['banner_tag'], FOOT='تبيان القرآن', FOOT_FONT=AR_FONT or f,
                                **({'NAME_FONT': nf} if nf and not need(t['title']) - cmap(nf, 0) else {})))
    if r.returncode:
        log.append(('banner', (r.stderr or r.stdout)[-300:]))
    os.unlink(tj.name)
    n = len(os.listdir(out))
    print(code, n, 'pictures', os.path.basename(f), 'PROBLEMS ' + str(log) if log else '', flush=True)
    return code, n, log


codes = [c for c in T if c != 'ar' and T[c]['ready'] and (not ONLY or c in ONLY)]
print('making pictures for', len(codes), 'languages', flush=True)
with ThreadPoolExecutor(max_workers=int(os.environ.get('JOBS', '4'))) as ex:
    res = list(ex.map(one, codes))
# عشر للهاتف، واثنتان للوحي (فاتحة وداكنة)، وثمان لجوجل، والعريضة
bad = [c for c, n, log in res if log or n < 21]
nofont = [c for c, n, log in res if log and log[0][0] == 'font']
print('made', len(res) - len(nofont), '| no font:', nofont or 'none', '| not complete:', [c for c in bad if c not in nofont] or 'none')
real = [c for c in bad if c not in nofont]
sys.exit(1 if real and len(real) > len(res) // 3 else 0)
