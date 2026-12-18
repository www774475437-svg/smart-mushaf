"""The App Store page of «دفتر الحسابات الذكي» in every language: texts, the 6.9-inch pictures and the short film,
from the store-media branch of smart-ledger (cloned into ./media). Runs only when he says «ارفع على أبل».

It changes only a version that is open for changes; a version waiting for Apple's review is never touched.
DO=look shows what each language has; DO=send fills them."""
import hashlib, json, os, sys, time, glob, urllib.request, urllib.error
import jwt

sys.path.insert(0, 'tool/store/ledger')
from listing import L, APPLE, NAMES  # noqa: E402
from whats_new import wn  # noqa: E402

e = os.environ
tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1100, 'aud': 'appstoreconnect-v1'},
                 e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})
M = 'media'
TAKEN = {'ar': ['دفتر الحسابات بلس', 'دفتر الحسابات برو: ديون ومحل', 'دفتر الحسابات، برو'], 'en': ['Smart Ledger: Debts & Shop', 'Smart Ledger – Debt Book', 'Smart Debt Ledger Book'], 'zh': ['智能账本：欠款与店铺', '智能账本·借贷记账', '智能欠款账本']}
DO = e.get('DO', 'look')
OPEN = ('PREPARE_FOR_SUBMISSION', 'REJECTED', 'METADATA_REJECTED', 'DEVELOPER_REJECTED', 'INVALID_BINARY')


def api(method, path, body=None):
    req = urllib.request.Request('https://api.appstoreconnect.apple.com' + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'})
    try:
        r = urllib.request.urlopen(req, timeout=60).read()
        return json.loads(r) if r else {}
    except urllib.error.HTTPError as x:
        msg = x.read().decode()[:1500]
        print('HTTP', x.code, method, path.split('?')[0], msg)
        return {'error': x.code, 'msg': msg}


def ok(r, what):
    good = 'error' not in r
    print(('done: ' if good else 'FAILED: ') + what)
    return good


def put_file(kind, rel, rel_type, rid, path, extra=None):
    blob = open(path, 'rb').read()
    attrs = {'fileName': os.path.basename(path), 'fileSize': len(blob)}
    if kind == 'appPreviews':
        attrs['mimeType'] = 'video/mp4'
    r = api('POST', f'/v1/{kind}', {'data': {'type': kind, 'attributes': attrs, 'relationships': {rel: {'data': {'type': rel_type, 'id': rid}}}}}).get('data')
    if not r:
        return False
    for op in r['attributes']['uploadOperations']:
        q = urllib.request.Request(op['url'], method=op['method'], data=blob[op['offset']:op['offset'] + op['length']],
                                   headers={h['name']: h['value'] for h in op['requestHeaders']})
        urllib.request.urlopen(q, timeout=300).read()
    a = {'uploaded': True, 'sourceFileChecksum': hashlib.md5(blob).hexdigest()}
    a.update(extra or {})
    return 'error' not in api('PATCH', f"/v1/{kind}/{r['id']}", {'data': {'type': kind, 'id': r['id'], 'attributes': a}})


app = api('GET', '/v1/apps?filter[bundleId]=com.abualathari.smartLedger')['data'][0]
aid = app['id']
vs = [v for v in api('GET', f'/v1/apps/{aid}/appStoreVersions?limit=20')['data'] if v['attributes'].get('platform') == 'IOS'][:4]
for v in vs:
    print('version', v['attributes']['versionString'], v['attributes'].get('appStoreState'))
for rs in api('GET', f'/v1/apps/{aid}/reviewSubmissions?limit=5').get('data', []):
    print('submission', rs['attributes'].get('state'), 'sent', rs['attributes'].get('submittedDate'))
ver = next((v for v in vs if (v['attributes'].get('appStoreState') or '') in OPEN), None)
locs = {l['attributes']['locale']: l for l in (api('GET', f"/v1/appStoreVersions/{ver['id']}/appStoreVersionLocalizations").get('data', []) if ver else [])}
print('languages on the open version:', sorted(locs) if ver else 'no version open for changes')
for lang in APPLE:
    have = sorted(glob.glob(f'{M}/{lang}/apple/*.png'))
    film = f'{M}/{lang}/video/short-apple-886x1920.mp4'
    print(f'  ready {lang}: {len(have)} pictures, film {os.path.exists(film)}')
if DO != 'send':
    sys.exit(0)
if ver is None:
    print('FAILED: no version is open for changes (a version waiting for review is never touched). Make the next version first.')
    sys.exit(1)
vid = ver['id']

# the name and subtitle live on the app's info that is open for changes
infos = api('GET', f'/v1/apps/{aid}/appInfos').get('data', [])
LIVE = ('READY_FOR_SALE', 'READY_FOR_DISTRIBUTION', 'ACCEPTED')
print('infos:', [(i['id'][:8], i['attributes'].get('appStoreState'), i['attributes'].get('state')) for i in infos])
# the name lines that can be changed are those of the version being prepared, never the ones in the store
info = next((i for i in infos if i['attributes'].get('appStoreState') not in LIVE and i['attributes'].get('state') not in LIVE), infos[0] if infos else None)
ilocs = {l['attributes']['locale']: l for l in (api('GET', f"/v1/appInfos/{info['id']}/appInfoLocalizations").get('data', []) if info else [])}

texts = {lang: (title, full) for code, lang, title, short, full in L}
for lang, (loc, sub, kw, promo) in APPLE.items():
    print('================', lang, loc)
    _, full = texts[lang]
    attrs = {'description': full, 'keywords': kw, 'promotionalText': promo,
             'supportUrl': 'https://t.me/alhsaar4', 'marketingUrl': 'https://www774475437-svg.github.io/smart-ledger/'}
    if ver['attributes'].get('versionString') != '1.0':
        attrs['whatsNew'] = wn(loc)
    l = locs.get(loc)
    if l is None:
        r = api('POST', '/v1/appStoreVersionLocalizations', {'data': {'type': 'appStoreVersionLocalizations', 'attributes': dict(attrs, locale=loc),
                'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
        if not ok(r, 'new language ' + loc):
            continue
        l = r['data']
    else:
        ok(api('PATCH', f"/v1/appStoreVersionLocalizations/{l['id']}", {'data': {'type': 'appStoreVersionLocalizations', 'id': l['id'], 'attributes': attrs}}), 'texts ' + loc)
    if info:
        # a new language of the version brings its own name line with it: read again before writing
        ilocs = {x['attributes']['locale']: x for x in api('GET', f"/v1/appInfos/{info['id']}/appInfoLocalizations?limit=50").get('data', [])}
        il = ilocs.get(loc)
        ia = {'name': NAMES[lang], 'subtitle': sub, 'privacyPolicyUrl': 'https://www774475437-svg.github.io/smart-ledger/privacy.html'}
        if il:
            # a name another app holds in that store is refused: the next of ours is tried
            for nm in [NAMES[lang]] + TAKEN.get(lang, []):
                ia['name'] = nm
                if ok(api('PATCH', f"/v1/appInfoLocalizations/{il['id']}", {'data': {'type': 'appInfoLocalizations', 'id': il['id'], 'attributes': ia}}), 'name «%s» and subtitle %s' % (nm, loc)):
                    break
        else:
            ok(api('POST', '/v1/appInfoLocalizations', {'data': {'type': 'appInfoLocalizations', 'attributes': dict(ia, locale=loc),
               'relationships': {'appInfo': {'data': {'type': 'appInfos', 'id': info['id']}}}}}), 'name and subtitle ' + loc)

    # the 6.9-inch pictures: what was there is replaced by this language's own
    files = sorted(glob.glob(f'{M}/{lang}/apple/*.png'))[:10]
    if files:
        sets = api('GET', f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets").get('data', [])
        st = next((x for x in sets if x['attributes']['screenshotDisplayType'] == 'APP_IPHONE_67'), None)
        if st is None:
            st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': 'APP_IPHONE_67'},
                     'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': l['id']}}}}}).get('data')
        else:
            old = api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', [])
            if len(old) == len(files) and all((x['attributes'].get('assetDeliveryState') or {}).get('state') in ('COMPLETE', 'UPLOAD_COMPLETE') for x in old) and e.get('AGAIN') != '1':
                print('pictures already there', loc)
                st = None
            else:
                for sh in old:
                    api('DELETE', f"/v1/appScreenshots/{sh['id']}")
        if st:
            n = sum(put_file('appScreenshots', 'appScreenshotSet', 'appScreenshotSets', st['id'], f) for f in files)
            print(f'done: {n} of {len(files)} pictures {loc}')

    # the short film
    film = f'{M}/{lang}/video/short-apple-886x1920.mp4'
    if os.path.exists(film):
        sets = api('GET', f"/v1/appStoreVersionLocalizations/{l['id']}/appPreviewSets").get('data', [])
        ps = next((x for x in sets if x['attributes']['previewType'] == 'IPHONE_67'), None)
        if ps is None:
            ps = api('POST', '/v1/appPreviewSets', {'data': {'type': 'appPreviewSets', 'attributes': {'previewType': 'IPHONE_67'},
                     'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': l['id']}}}}}).get('data')
        else:
            oldp = api('GET', f"/v1/appPreviewSets/{ps['id']}/appPreviews").get('data', [])
            if oldp and e.get('AGAIN') != '1':
                print('film already there', loc)
                ps = None
            else:
                for pv in oldp:
                    api('DELETE', f"/v1/appPreviews/{pv['id']}")
        if ps:
            print(('done: ' if put_file('appPreviews', 'appPreviewSet', 'appPreviewSets', ps['id'], film, {'previewFrameTimeCode': '00:00:07:00'}) else 'FAILED: ') + 'film ' + loc)
