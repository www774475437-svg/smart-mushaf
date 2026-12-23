"""صور صفحة المتجر بكل لغة، بتصميم الصور العربية نفسه (tool/store_art.py و tool/play_banner.py) والكلام بلغة أهلها.

  python3 tool/world/pics.py <texts.json> <صور الواجهة العربية> <صور الواجهة الإنجليزية> <المخرج> [رموز…]
لكل لغة جاهزة مجلد <المخرج>/<الرمز>/ فيه phone_01..10.jpg (آيفون)، ipad_01..10.jpg، play_01..08.jpg، fg.jpg (صورة جوجل العريضة).
اللغات المكتوبة من اليمين تأخذ صور الواجهة العربية، والباقي صور الواجهة الإنجليزية. الخط يختاره النظام بحسب اللغة (Noto).
"""
import json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

TEXTS, SRC_AR, SRC_EN, OUT = sys.argv[1:5]
ONLY = sys.argv[5:]
T = json.load(open(TEXTS, encoding='utf-8'))
ROOT = os.path.normpath(os.path.dirname(os.path.abspath(__file__)) + '/../..')
FC = {'zh': 'zh-cn', 'zht': 'zh-tw', 'ckb': 'ku-iq', 'fil': 'fil', 'no': 'nb'}
BCP = {'zh': 'zh-Hans', 'zht': 'zh-Hant', 'no': 'nb'}
ARABIC = {'ur', 'fa', 'ps', 'ckb', 'sd', 'ug'}
AR_FONT = os.environ.get('AR_FONT', '')


def font(code):
    """ملف الخط العريض الذي يكتب هذه اللغة، ورقمه إن كان في مجموعة خطوط"""
    pat = 'Noto Sans Arabic:bold' if code in ARABIC else 'Noto Sans:lang=%s:bold' % FC.get(code, code)
    r = subprocess.run(['fc-match', '-f', '%{file}|%{index}', pat], capture_output=True, text=True).stdout.strip()
    f, _, i = r.partition('|')
    return f, i or '0'


def one(code):
    t = T[code]
    src = SRC_AR if t['dir'] == 'rtl' else SRC_EN
    out = os.path.join(OUT, code)
    os.makedirs(out, exist_ok=True)
    f, idx = font(code)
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
                       env=dict(env, NAME=t['title'], LINE1=t['holy_quran'], TAG=t['banner_tag'], FOOT='تبيان القرآن', FOOT_FONT=AR_FONT or f))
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
bad = [c for c, n, log in res if log or n < 29]
print('made', len(res), '| not complete:', bad or 'none')
sys.exit(1 if bad and len(bad) > len(res) // 3 else 0)
