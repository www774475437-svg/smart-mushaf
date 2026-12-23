"""صفحة «تبيان القرآن» في App Store بكل اللغات التي يقبلها أبل (طلبه 2026-12-22): الاسم والسطر والوصف والكلمات والصور بلغة الهاتف.
على طريقة «القرآن كروما» (docs/store/tools/apple_world.py هناك)، بنصوص تبيان وصوره.

يعمل على نسخة قابلة للتعديل موجودة أصلاً (يفتحها appstore.yml للآيفون، و mac-page.yml للماك)، ولا يمسّ العربية (ar-SA):
نصوصها وصورها يضعها ذانك الملفان. يُعاد تشغيله بأمان: الصورة التي لم تتغير لا تُرفع من جديد.

  PLAT=IOS|MAC_OS  TEXTS=texts.json (من tool/world/texts.py)  PICS=مجلد فيه <رمز اللغة>/phone_01.jpg…  LANGS=رموز مختارة (اختياري)
  WATCH_DIR=مجلد صور الساعة (اختياري)
  NAMES=1 اسم التطبيق وسطره بكل لغة    PRIMARY=en-US يجعل الإنجليزية لغة الصفحة الأساسية (لمن ليست لغته بين اللغات)
  SUBMIT=1 يرفق أحدث بناء صالح (≥ MIN_BUILD) ويرسل النسخة للمراجعة    ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8
"""
import glob, hashlib, json, os, sys, threading, time, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
import jwt

e = os.environ
BID = 'com.abualathari.smartMushaf'
PLAT = e.get('PLAT', 'IOS')
SITE = 'https://www774475437-svg.github.io/smart-mushaf/'
HERE = os.path.dirname(os.path.abspath(__file__))
L = json.load(open(HERE + '/locales.json', encoding='utf-8'))
T = json.load(open(e['TEXTS'], encoding='utf-8'))
PICS = (e.get('PICS') or '').rstrip('/') + '/'
ONLY = set(filter(None, (e.get('LANGS') or '').replace(' ', '').split(',')))
EDIT = ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED')
_tok = {'v': None, 'at': 0}
_lk = threading.Lock()
out_lk = threading.Lock()


def say(*a):
    with out_lk:
        print(*a, flush=True)


def token():
    with _lk:
        if time.time() - _tok['at'] > 540:
            now = int(time.time())
            _tok['v'] = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 1100, 'aud': 'appstoreconnect-v1'},
                                   e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})
            _tok['at'] = time.time()
        return _tok['v']


def api(method, path, body=None, quiet=False):
    err = None
    for k in range(9):
        req = urllib.request.Request('https://api.appstoreconnect.apple.com' + path, method=method,
                                     data=json.dumps(body).encode() if body else None,
                                     headers={'Authorization': 'Bearer ' + token(), 'Content-Type': 'application/json'})
        try:
            r = urllib.request.urlopen(req, timeout=90).read()
            return json.loads(r) if r else {}
        except urllib.error.HTTPError as x:
            t = x.read().decode(errors='replace')
            if x.code == 429:                      # حدّ أبل في الساعة: ننتظر ثم نكمل
                time.sleep(min(300, 45 * (k + 1))); err = '429'; continue
            if x.code == 401 and k < 3:
                _tok['at'] = 0; continue
            if x.code >= 500 and k < 4:
                time.sleep(6 * (k + 1)); continue
            if not quiet:
                say('HTTP', x.code, method, path.split('?')[0], ' '.join(t.split())[:500])
            return {'error': x.code, 'text': t}
        except Exception as x:                     # انقطاع أو مهلة
            err = str(x)[:80]; time.sleep(5 * (k + 1))
    say('NO ANSWER', method, path.split('?')[0], err)
    return {'error': 0, 'text': err or ''}


def pages(path):
    out, nxt = [], path
    while nxt:
        r = api('GET', nxt)
        out += r.get('data', [])
        nxt = (r.get('links') or {}).get('next')
        if nxt: nxt = nxt.replace('https://api.appstoreconnect.apple.com', '')
    return out


apps = [a for a in api('GET', '/v1/apps?filter[bundleId]=' + BID).get('data', []) if a['attributes']['bundleId'] == BID]
assert len(apps) == 1, 'app not found'
aid = apps[0]['id']
vers = api('GET', f'/v1/apps/{aid}/appStoreVersions?filter[platform]={PLAT}&limit=20').get('data', [])
for v in vers[:4]:
    say('version', PLAT, v['attributes']['versionString'], v['attributes'].get('appStoreState'))
edit = [v for v in vers if v['attributes'].get('appStoreState') in EDIT]
if not edit:
    say('NO EDITABLE VERSION for', PLAT, '— open one first; nothing changed'); sys.exit(1)
ver = edit[0]; vid = ver['id']
live = any(v['attributes'].get('appStoreState') in ('READY_FOR_SALE', 'REPLACED_WITH_NEW_VERSION', 'REMOVED_FROM_SALE') for v in vers)
say('editing', ver['attributes']['versionString'], '| released before on this platform:', live)

SETS = [('APP_IPHONE_67', 'phone_*.jpg'), ('APP_IPAD_PRO_3GEN_129', 'ipad_*.jpg')] if PLAT == 'IOS' else []   # صور الماك تبقى كما هي
WATCH = sorted(glob.glob((e.get('WATCH_DIR') or '/nonexistent').rstrip('/') + '/*.png')) if PLAT == 'IOS' else []
# لغة لم تكتمل ترجمتها بعد لا تُفتح لها صفحة: تبقى على الإنجليزية (اللغة الأساسية) إلى أن تكتمل، ثم تُضاف في تشغيل لاحق
ready = lambda c: bool(T[c].get('ready'))
todo = [(loc, code) for loc, code in L['apple'].items() if loc != 'ar-SA' and code in T and ready(code) and (not ONLY or loc in ONLY or code in ONLY)]
say('not ready yet (stay in English):', ' '.join(sorted(set(c for l, c in L['apple'].items() if c in T and not ready(c)))) or '-')
say('locales to fill:', len(todo))
have = {l['attributes']['locale']: l for l in pages(f'/v1/appStoreVersions/{vid}/appStoreVersionLocalizations?limit=200')}
stat = {'texts': 0, 'shots': 0, 'kept': 0, 'bad': []}


def texts(loc, code):
    t = T[code]
    attrs = {'description': t['full'], 'keywords': t['keywords'][:100], 'promotionalText': t['promo'][:170], 'supportUrl': SITE + 'support.html', 'marketingUrl': SITE}
    if live: attrs['whatsNew'] = t['news']
    l = have.get(loc)
    if not l:
        r = api('POST', '/v1/appStoreVersionLocalizations', {'data': {'type': 'appStoreVersionLocalizations', 'attributes': dict(attrs, locale=loc),
                'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
        if 'data' not in r: return None
        return r['data']['id']
    r = api('PATCH', f"/v1/appStoreVersionLocalizations/{l['id']}", {'data': {'type': 'appStoreVersionLocalizations', 'id': l['id'], 'attributes': attrs}})
    return l['id'] if 'data' in r else None


def put_set(lid, kind, files, loc):
    sets = api('GET', f'/v1/appStoreVersionLocalizations/{lid}/appScreenshotSets?limit=50').get('data', [])
    st = next((s for s in sets if s['attributes']['screenshotDisplayType'] == kind), None)
    if not st:
        st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': kind},
                 'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': lid}}}}}).get('data')
    if not st: return False
    blobs = [(os.path.basename(f), open(f, 'rb').read()) for f in files]
    old = api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots?limit=50").get('data', [])
    same = len(old) == len(blobs) and all(o['attributes'].get('sourceFileChecksum') == hashlib.md5(b).hexdigest()
                                          and (o['attributes'].get('assetDeliveryState') or {}).get('state') == 'COMPLETE' for o, (_n, b) in zip(old, blobs))
    if same:
        stat['kept'] += len(blobs); return True
    for o in old:
        api('DELETE', f"/v1/appScreenshots/{o['id']}")
    ok = 0
    for name, b in blobs:
        s = api('POST', '/v1/appScreenshots', {'data': {'type': 'appScreenshots', 'attributes': {'fileName': name, 'fileSize': len(b)},
                'relationships': {'appScreenshotSet': {'data': {'type': 'appScreenshotSets', 'id': st['id']}}}}})
        if 'data' not in s: continue
        try:
            for op in s['data']['attributes']['uploadOperations']:
                rq = urllib.request.Request(op['url'], method=op['method'], data=b[op['offset']:op['offset'] + op['length']],
                                            headers={h['name']: h['value'] for h in op['requestHeaders']})
                urllib.request.urlopen(rq, timeout=180).read()
        except Exception as x:
            say('upload failed', loc, kind, name, str(x)[:80]); continue
        r = api('PATCH', f"/v1/appScreenshots/{s['data']['id']}", {'data': {'type': 'appScreenshots', 'id': s['data']['id'],
                'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(b).hexdigest()}}})
        ok += 'data' in r
    stat['shots'] += ok
    return ok == len(blobs)


def one(item):
    loc, code = item
    lid = texts(loc, code)
    if not lid:
        stat['bad'].append(loc + ':texts'); say('texts NOT set', loc); return
    stat['texts'] += 1
    good = True
    if PICS != '/' and e.get('SHOTS', '1') == '1':
        for kind, pat in SETS:
            files = sorted(glob.glob(PICS + code + '/' + pat), key=lambda f: int(''.join(c for c in os.path.basename(f) if c.isdigit()) or 0))
            if not files: say('no pictures for', loc, kind); good = False; continue
            good = put_set(lid, kind, files, loc) and good
        if WATCH: good = put_set(lid, e.get('WATCH_KIND', 'APP_WATCH_SERIES_10'), WATCH, loc) and good
    if not good: stat['bad'].append(loc + ':pictures')
    say('done', loc, '(' + code + ')', 'ok' if good else 'PICTURES NOT COMPLETE')


with ThreadPoolExecutor(max_workers=int(e.get('THREADS', '4'))) as ex:
    list(ex.map(one, todo))
say('texts set:', stat['texts'], '| pictures uploaded:', stat['shots'], '| pictures already there:', stat['kept'], '| problems:', stat['bad'] or 'none')

# اسم التطبيق وسطره بكل لغة (على مستوى التطبيق، يشمل الآيفون والماك معاً)
if e.get('NAMES') == '1':
    infos = api('GET', f'/v1/apps/{aid}/appInfos').get('data', [])
    info = next((i for i in infos if (i['attributes'].get('state') or i['attributes'].get('appStoreState')) in EDIT + ('WAITING_FOR_REVIEW',)), None) or (infos[-1] if infos else None)
    il = {l['attributes']['locale']: l for l in pages(f"/v1/appInfos/{info['id']}/appInfoLocalizations?limit=200")} if info else {}
    pp = next((l['attributes'].get('privacyPolicyUrl') for l in il.values() if l['attributes'].get('privacyPolicyUrl')), SITE + 'privacy.html')
    n_ok, n_bad = 0, []
    for loc, code in todo:
        t = T[code]
        for name in dict.fromkeys([t['title'][:30], 'Tibyan Al-Quran: Holy Quran', 'Tibyan Al-Quran - Quran Kareem']):   # اسم مأخوذ في المتجر بتلك اللغة: يُجرَّب ما بعده
            a = {'name': name, 'subtitle': t['subtitle'][:30], 'privacyPolicyUrl': pp}
            l = il.get(loc)
            r = api('PATCH', f"/v1/appInfoLocalizations/{l['id']}", {'data': {'type': 'appInfoLocalizations', 'id': l['id'], 'attributes': a}}, quiet=True) if l else \
                api('POST', '/v1/appInfoLocalizations', {'data': {'type': 'appInfoLocalizations', 'attributes': dict(a, locale=loc),
                    'relationships': {'appInfo': {'data': {'type': 'appInfos', 'id': info['id']}}}}}, quiet=True)
            if 'data' in r:
                n_ok += 1; il[loc] = r['data']; break
            why = ' '.join(str(r.get('text', '')).split())[:160]
        else:
            n_bad.append(loc); say('name NOT set', loc, why)
    say('names set:', n_ok, '| not set:', n_bad or 'none')

if e.get('PRIMARY'):
    r = api('PATCH', f'/v1/apps/{aid}', {'data': {'type': 'apps', 'id': aid, 'attributes': {'primaryLocale': e['PRIMARY']}}})
    say('primary language', e['PRIMARY'], 'ok' if 'data' in r else 'NOT changed')

if e.get('SUBMIT') == '1':
    if stat['bad']:
        say('NOT SUBMITTED: some locales are not complete'); sys.exit(1)
    b = api('GET', f'/v1/appStoreVersions/{vid}/build').get('data')
    if not b:
        bl = api('GET', f'/v1/builds?filter[app]={aid}&filter[preReleaseVersion.platform]={PLAT}&sort=-uploadedDate&limit=8').get('data', [])
        ok_b = [x for x in bl if x['attributes'].get('processingState') == 'VALID' and not x['attributes'].get('expired') and int(x['attributes']['version']) >= int(e.get('MIN_BUILD') or 0)]
        if not ok_b: say('NOT SUBMITTED: no valid build'); sys.exit(1)
        r = api('PATCH', f'/v1/appStoreVersions/{vid}/relationships/build', {'data': {'type': 'builds', 'id': ok_b[0]['id']}})
        if 'error' in r: say('NOT SUBMITTED: build not attached'); sys.exit(1)
        api('PATCH', f"/v1/builds/{ok_b[0]['id']}", {'data': {'type': 'builds', 'id': ok_b[0]['id'], 'attributes': {'usesNonExemptEncryption': False}}}, quiet=True)
        say('build attached', ok_b[0]['attributes']['version'])
    subs = api('GET', f'/v1/apps/{aid}/reviewSubmissions?filter[state]=READY_FOR_REVIEW,UNRESOLVED_ISSUES&filter[platform]={PLAT}&limit=5').get('data', [])
    sub = subs[0] if subs else api('POST', '/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': PLAT},
                                   'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}}).get('data')
    if not sub: say('NOT SUBMITTED: review request not opened'); sys.exit(1)
    if not api('GET', f"/v1/reviewSubmissions/{sub['id']}/items").get('data'):
        it = api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
            'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': sub['id']}}, 'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
        if 'error' in it: say('NOT SUBMITTED: version not added to the review request'); sys.exit(1)
    r = api('PATCH', f"/v1/reviewSubmissions/{sub['id']}", {'data': {'type': 'reviewSubmissions', 'id': sub['id'], 'attributes': {'submitted': True}}})
    say('SENT FOR REVIEW' if 'data' in r else 'NOT SUBMITTED', PLAT)
    if 'data' not in r: sys.exit(1)
sys.exit(1 if stat['bad'] else 0)
