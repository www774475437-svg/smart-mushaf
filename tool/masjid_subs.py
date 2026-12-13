"""«ترجمة المسجد»: ينشئ اشتراك «المحرّك الأقوى» الشهري ($3.99) في App Store Connect إن لم يكن موجودًا،
ويكمل ما ينقصه (الاسم، السعر في كل الدول، التوفر، صورة المراجعة). يُشغَّل مع كل بناء، ولا يكرر ما هو موجود."""
import hashlib, json, os, time, urllib.request, urllib.error
import jwt

e = os.environ
BID = 'com.abualathari.masjidTranslate'
PID = 'masjid_pro_monthly'
tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1200, 'aud': 'appstoreconnect-v1'},
                 e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})


def api(method, path, body=None):
    url = path if path.startswith('http') else 'https://api.appstoreconnect.apple.com' + path
    req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body else None,
                                 headers={'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'})
    try:
        r = urllib.request.urlopen(req, timeout=60).read()
        return json.loads(r) if r else {}
    except urllib.error.HTTPError as x:
        msg = x.read().decode()[:500]
        print('HTTP', x.code, method, url.split('?')[0].replace('https://api.appstoreconnect.apple.com', ''), msg)
        return {'error': x.code, 'msg': msg}


def pages(path):
    out = []
    while path:
        r = api('GET', path)
        out += r.get('data', [])
        path = (r.get('links') or {}).get('next')
    return out


def ok(r, what):
    good = 'error' not in r
    print(('done: ' if good else 'FAILED: ') + what)
    return good


apps = [a for a in api('GET', f'/v1/apps?filter[bundleId]={BID}').get('data', []) if a['attributes']['bundleId'] == BID]
if not apps:
    print('app record not found'); raise SystemExit(0)
aid = apps[0]['id']

# المجموعة
groups = api('GET', f'/v1/apps/{aid}/subscriptionGroups').get('data', [])
g = groups[0] if groups else api('POST', '/v1/subscriptionGroups', {'data': {'type': 'subscriptionGroups',
        'attributes': {'referenceName': 'Masjid Pro'}, 'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}}).get('data')
if not g:
    print('FAILED: subscription group'); raise SystemExit(0)
gl = {x['attributes']['locale'] for x in api('GET', f"/v1/subscriptionGroups/{g['id']}/subscriptionGroupLocalizations").get('data', [])}
for loc, name in (('ar-SA', 'ترجمة المسجد'), ('en-US', 'Masjid Translate')):
    if loc not in gl:
        ok(api('POST', '/v1/subscriptionGroupLocalizations', {'data': {'type': 'subscriptionGroupLocalizations',
           'attributes': {'locale': loc, 'name': name},
           'relationships': {'subscriptionGroup': {'data': {'type': 'subscriptionGroups', 'id': g['id']}}}}}), 'group name ' + loc)

# الاشتراك
subs = [s for s in api('GET', f"/v1/subscriptionGroups/{g['id']}/subscriptions").get('data', []) if s['attributes']['productId'] == PID]
s = subs[0] if subs else api('POST', '/v1/subscriptions', {'data': {'type': 'subscriptions',
        'attributes': {'name': 'Pro engine monthly', 'productId': PID, 'subscriptionPeriod': 'ONE_MONTH', 'groupLevel': 1, 'familySharable': False,
                       'reviewNote': 'Home page > «المحرّك» > «الأقوى» (or Settings > «المحرّك الأقوى»). The Standard engine is free; Pro (Deepgram speech + Gemini translation) has 60 free minutes, then this monthly subscription.'},
        'relationships': {'group': {'data': {'type': 'subscriptionGroups', 'id': g['id']}}}}}).get('data')
if not s:
    print('FAILED: subscription'); raise SystemExit(0)
sid = s['id']

sl = {x['attributes']['locale'] for x in api('GET', f'/v1/subscriptions/{sid}/subscriptionLocalizations').get('data', [])}
for loc, name, desc in (('ar-SA', 'المحرّك الأقوى', 'ترجمة أدق للخطب والدروس طوال الشهر'),
                        ('en-US', 'Pro engine', 'More accurate live translation, monthly')):
    if loc not in sl:
        ok(api('POST', '/v1/subscriptionLocalizations', {'data': {'type': 'subscriptionLocalizations',
           'attributes': {'locale': loc, 'name': name, 'description': desc},
           'relationships': {'subscription': {'data': {'type': 'subscriptions', 'id': sid}}}}}), 'name and description ' + loc)

# السعر: 3.99 دولار، ومقابله في كل الدول
if not api('GET', f'/v1/subscriptions/{sid}/prices?limit=5').get('data'):
    pts = pages(f'/v1/subscriptions/{sid}/pricePoints?filter[territory]=USA&limit=200')
    pp = next((p for p in pts if p['attributes'].get('customerPrice') == '3.99'), None)
    if not pp:
        print('FAILED: no 3.99 price point')
    else:
        def price(ppid, terr):
            return 'error' not in api('POST', '/v1/subscriptionPrices', {'data': {'type': 'subscriptionPrices',
                'attributes': {'preserveCurrentPrice': False},
                'relationships': {'subscription': {'data': {'type': 'subscriptions', 'id': sid}},
                                  'subscriptionPricePoint': {'data': {'type': 'subscriptionPricePoints', 'id': ppid}},
                                  'territory': {'data': {'type': 'territories', 'id': terr}}}}})
        n = int(price(pp['id'], 'USA'))
        for q in pages(f"/v1/subscriptionPricePoints/{pp['id']}/equalizations?include=territory&limit=200"):
            terr = ((q.get('relationships') or {}).get('territory') or {}).get('data', {}).get('id')
            if terr and terr != 'USA':
                n += int(price(q['id'], terr))
        print(f'done: price set in {n} territories')

# التوفر في كل الدول
if not api('GET', f'/v1/subscriptions/{sid}/subscriptionAvailability').get('data'):
    ts = [t['id'] for t in pages('/v1/territories?limit=200') if t['id'] != 'CHN']
    ok(api('POST', '/v1/subscriptionAvailabilities', {'data': {'type': 'subscriptionAvailabilities', 'attributes': {'availableInNewTerritories': True},
       'relationships': {'subscription': {'data': {'type': 'subscriptions', 'id': sid}},
                         'availableTerritories': {'data': [{'type': 'territories', 'id': t} for t in ts]}}}}), 'availability')

# صورة المراجعة
shot_path = e.get('REVIEW_SHOT', '')
old = api('GET', f'/v1/subscriptions/{sid}/appStoreReviewScreenshot').get('data')
if old and (old['attributes'].get('assetDeliveryState') or {}).get('state') == 'FAILED':
    api('DELETE', f"/v1/subscriptionAppStoreReviewScreenshots/{old['id']}")
    old = None
if not old and shot_path and os.path.exists(shot_path):
    shot = open(shot_path, 'rb').read()
    r = api('POST', '/v1/subscriptionAppStoreReviewScreenshots', {'data': {'type': 'subscriptionAppStoreReviewScreenshots',
            'attributes': {'fileName': 'review.png', 'fileSize': len(shot)},
            'relationships': {'subscription': {'data': {'type': 'subscriptions', 'id': sid}}}}}).get('data')
    if r:
        for op in r['attributes']['uploadOperations']:
            q = urllib.request.Request(op['url'], method=op['method'], data=shot[op['offset']:op['offset'] + op['length']],
                                       headers={h['name']: h['value'] for h in op['requestHeaders']})
            urllib.request.urlopen(q, timeout=180).read()
        ok(api('PATCH', f"/v1/subscriptionAppStoreReviewScreenshots/{r['id']}", {'data': {'type': 'subscriptionAppStoreReviewScreenshots',
           'id': r['id'], 'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(shot).hexdigest()}}}), 'review picture')

st = api('GET', f'/v1/subscriptions/{sid}').get('data', {}).get('attributes', {})
print('SUBSCRIPTION', PID, 'state:', st.get('state'))

# تجربة مجانية 7 أيام لمن يشترك أول مرة، في كل الدول
if not api('GET', f'/v1/subscriptions/{sid}/introductoryOffers?limit=5').get('data'):
    ts = [t['id'] for t in pages('/v1/territories?limit=200') if t['id'] != 'CHN']
    n = 0
    for terr in ts:
        n += 'error' not in api('POST', '/v1/subscriptionIntroductoryOffers', {'data': {'type': 'subscriptionIntroductoryOffers',
            'attributes': {'duration': 'ONE_WEEK', 'offerMode': 'FREE_TRIAL', 'numberOfPeriods': 1},
            'relationships': {'subscription': {'data': {'type': 'subscriptions', 'id': sid}},
                              'territory': {'data': {'type': 'territories', 'id': terr}}}}})
    print(f'done: 7-day free trial in {n} territories')
