"""صفحة «تبيان القرآن» في Google Play بكل اللغات التي يقبلها جوجل (طلبه 2026-12-22): الاسم والوصف والصور بلغة الهاتف.
على طريقة «القرآن كروما» (docs/store/tools/play_world.py هناك)، بنصوص تبيان وصوره. العربية لا تُمسّ: يرفعها play-upload.yml.

يعمل بحساب الخدمة play-upload (هوية GitHub، بلا مفاتيح). يُعاد تشغيله بأمان: الصورة التي لم تتغير لا تُرفع من جديد.
تُحفظ اللغات على دفعات (كل دفعة تعديل واحد يُعتمد)، فإن انقطع العمل بقي ما اكتمل.

  TEXTS=texts.json (من texts.py)   PICS=مجلد فيه <رمز اللغة>/play1.jpg…   LANGS=رموز مختارة (اختياري)
  DEFAULT=en-US يجعل الإنجليزية لغة الصفحة الأساسية (لمن ليست لغته بين اللغات)
"""
import glob, hashlib, json, os, sys, time
import requests
import google.auth
from google.auth.transport.requests import AuthorizedSession

e = os.environ
PKG = 'com.abualathari.smart_mushaf'
A = f'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}'
U = f'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}'
HERE = os.path.dirname(os.path.abspath(__file__))
L = json.load(open(HERE + '/locales.json', encoding='utf-8'))
T = json.load(open(e['TEXTS'], encoding='utf-8'))
PICS = (e.get('PICS') or '').rstrip('/') + '/'
ONLY = set(filter(None, (e.get('LANGS') or '').replace(' ', '').split(',')))
BATCH = int(e.get('BATCH', '12'))
cred, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/androidpublisher'])
s = AuthorizedSession(cred)


def call(method, url, what, **kw):
    for k in range(5):
        try:
            r = s.request(method, url, timeout=300, **kw)
        except Exception as x:
            time.sleep(5 * (k + 1)); err = str(x)[:100]; continue
        if r.status_code in (429, 500, 502, 503) and k < 4:
            time.sleep(10 * (k + 1)); continue
        if r.status_code >= 300:
            print('FAILED', what, r.status_code, ' '.join(r.text.split())[:300], flush=True); return None
        return r.json() if r.text else {}
    print('NO ANSWER', what, flush=True); return None


def num(f): return int(''.join(c for c in os.path.basename(f) if c.isdigit()) or 0)


def icon_for(E, edit_id, loc):
    """أيقونة المتجر في صفحة اللغة loc: إن لم تكن فيها نُسخت من صفحة اللغة الأساسية الحالية، فإن تعذّر فمن أيقونة التطبيق"""
    import io
    from PIL import Image
    if (call('GET', f'{E}/listings/{loc}/icon', 'icon of ' + loc) or {}).get('images'):
        return True
    blob = None
    cur = (call('GET', f'{E}/details', 'details') or {}).get('defaultLanguage')
    old = (call('GET', f'{E}/listings/{cur}/icon', 'icon of ' + str(cur)) or {}).get('images', []) if cur else []
    if old and old[0].get('url'):
        try:
            raw = requests.get(old[0]['url'] + '=s512', timeout=60).content
            im = Image.open(io.BytesIO(raw))
            if im.size == (512, 512):
                b = io.BytesIO(); im.convert('RGBA').save(b, 'PNG'); blob = b.getvalue()
                print('icon copied from', cur, flush=True)
        except Exception as x:
            print('icon of', cur, 'not read:', str(x)[:100], flush=True)
    if blob is None:
        f = os.path.join(HERE, '..', '..', 'assets', 'images', 'logo.png')
        if not os.path.exists(f):
            return False
        b = io.BytesIO(); Image.open(f).convert('RGBA').resize((512, 512), Image.LANCZOS).save(b, 'PNG'); blob = b.getvalue()
        print('icon taken from the app icon', flush=True)
    r = call('POST', f"{U}/edits/{edit_id}/listings/{loc}/icon?uploadType=media", 'icon ' + loc, data=blob, headers={'Content-Type': 'image/png'})
    return r is not None


# لغة لم تكتمل ترجمتها بعد لا تُفتح لها صفحة: تبقى على الإنجليزية (اللغة الأساسية) إلى أن تكتمل، ثم تُضاف في تشغيل لاحق
ready = lambda c: bool(T[c].get('ready'))
todo = [(loc, code) for loc, code in L['play'].items() if code != 'ar' and code in T and ready(code) and (not ONLY or loc in ONLY or code in ONLY)]
print('not ready yet (stay in English):', ' '.join(sorted(set(c for l, c in L['play'].items() if c in T and not ready(c)))) or '-', flush=True)
print('locales to fill:', len(todo), flush=True)
stat = {'texts': 0, 'up': 0, 'kept': 0, 'bad': []}
for b0 in range(0, len(todo), BATCH):
    ed = call('POST', f'{A}/edits', 'open edit')
    if not ed: sys.exit(1)
    E = f"{A}/edits/{ed['id']}"
    for loc, code in todo[b0:b0 + BATCH]:
        t = T[code]
        r = call('PUT', f'{E}/listings/{loc}', 'listing ' + loc, json={'language': loc, 'title': (t.get('play_title') or t['title'])[:30], 'shortDescription': t['short'][:80], 'fullDescription': t['full'][:4000]})
        if r is None:
            stat['bad'].append(loc + ':texts'); continue
        stat['texts'] += 1
        if PICS == '/' or e.get('SHOTS', '1') != '1': continue
        good = True
        for kind, pat in (('featureGraphic', 'fg.jpg'), ('phoneScreenshots', 'play_*.jpg'), ('sevenInchScreenshots', 'ipad_*.jpg'), ('tenInchScreenshots', 'ipad_*.jpg')):
            files = sorted(glob.glob(PICS + code + '/' + pat), key=num)[:8]
            if not files: good = False; continue
            blobs = [open(f, 'rb').read() for f in files]
            old = (call('GET', f'{E}/listings/{loc}/{kind}', f'{loc} {kind} list') or {}).get('images', [])
            if len(old) == len(blobs) and all(o.get('sha256') == hashlib.sha256(b).hexdigest() for o, b in zip(old, blobs)):
                stat['kept'] += len(blobs); continue
            call('DELETE', f'{E}/listings/{loc}/{kind}', f'{loc} {kind} clear')
            for f, b in zip(files, blobs):
                r = call('POST', f"{U}/edits/{ed['id']}/listings/{loc}/{kind}?uploadType=media", f'{loc} {kind} {os.path.basename(f)}', data=b, headers={'Content-Type': 'image/jpeg'})
                if r is None: good = False
                else: stat['up'] += 1
        if not good: stat['bad'].append(loc + ':pictures')
        print('done', loc, '(' + code + ')', 'ok' if good else 'PICTURES NOT COMPLETE', flush=True)
    if e.get('DEFAULT') and b0 + BATCH >= len(todo):
        # جوجل لا يقبل لغة أساسية بلا أيقونة في صفحتها: تُنسخ إليها أيقونة اللغة الأساسية الحالية كما هي
        if icon_for(E, ed['id'], e['DEFAULT']):
            r = call('PATCH', f'{E}/details', 'default language', json={'defaultLanguage': e['DEFAULT']})
            print('default language', e['DEFAULT'], 'ok' if r is not None else 'NOT changed', flush=True)
        else:
            print('default language NOT changed: no icon for', e['DEFAULT'], flush=True)
    r = s.post(f'{E}:commit')
    if r.status_code >= 300 and 'changesNotSentForReview' in r.text:
        r = s.post(f'{E}:commit?changesNotSentForReview=true')
    print('commit batch', b0 // BATCH + 1, 'ok' if r.status_code < 300 else 'FAILED ' + ' '.join(r.text.split())[:300], flush=True)
    if r.status_code >= 300: stat['bad'].append('commit%d' % (b0 // BATCH + 1))
print('texts set:', stat['texts'], '| pictures uploaded:', stat['up'], '| pictures already there:', stat['kept'], '| problems:', stat['bad'] or 'none')
sys.exit(1 if stat['bad'] else 0)
