"""The App Store page of «دفتر الحسابات الذكي» through the App Store Connect API: what is there (DO=look),
filling what is missing (DO=prepare), and sending it to Apple's review with its subscriptions and tips (DO=submit)."""
import hashlib, json, os, sys, time, urllib.request, urllib.error
import jwt

e = os.environ
tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1100, 'aud': 'appstoreconnect-v1'},
                 e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})
D = 'tool/store/ledger/'
sys.path.insert(0, D)
from whats_new import wn  # noqa: E402
VER = e.get('VER') or '1.2'


def api(method, path, body=None):
    req = urllib.request.Request('https://api.appstoreconnect.apple.com' + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'})
    try:
        r = urllib.request.urlopen(req, timeout=60).read()
        return json.loads(r) if r else {}
    except urllib.error.HTTPError as x:
        msg = x.read().decode()[:3000]
        print('HTTP', x.code, method, path.split('?')[0], msg)
        return {'error': x.code, 'msg': msg}


def ok(r, what):
    good = 'error' not in r
    print(('done: ' if good else 'FAILED: ') + what)
    return good


def rd(name):
    return open(D + name, encoding='utf-8').read().strip()


def pages(path):
    out = []
    while path:
        r = api('GET', path)
        out += r.get('data', [])
        path = (r.get('links', {}).get('next') or '').replace('https://api.appstoreconnect.apple.com', '') or None
    return out


app = api('GET', '/v1/apps?filter[bundleId]=com.abualathari.smartLedger')['data'][0]
aid = app['id']
print('app:', app['attributes']['name'], aid, app['attributes'].get('primaryLocale'))
vs = [v for v in api('GET', f'/v1/apps/{aid}/appStoreVersions?limit=20')['data'] if v['attributes'].get('platform') == 'IOS'][:4]
for v in vs:
    a = v['attributes']
    b = api('GET', f"/v1/appStoreVersions/{v['id']}/build").get('data')
    print('version', a['versionString'], a.get('appStoreState'), '| copyright', a.get('copyright'), '| build', b and b['attributes']['version'])
    for l in api('GET', f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations").get('data', []):
        la = l['attributes']
        print('  page', la['locale'], {k: len(la.get(k) or '') for k in ('description', 'keywords', 'promotionalText')}, la.get('supportUrl'))
        for s in api('GET', f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets?include=appScreenshots").get('data', []):
            print('    screenshots', s['attributes']['screenshotDisplayType'], len((s.get('relationships', {}).get('appScreenshots', {}).get('data')) or []))
        for ps in api('GET', f"/v1/appStoreVersionLocalizations/{l['id']}/appPreviewSets").get('data', []):
            for pv in api('GET', f"/v1/appPreviewSets/{ps['id']}/appPreviews").get('data', []):
                pa = pv['attributes']
                print('    film', ps['attributes']['previewType'], pa.get('fileName'), (pa.get('assetDeliveryState') or {}).get('state'), (pa.get('assetDeliveryState') or {}).get('errors'), bool(pa.get('videoUrl')))
builds = api('GET', f'/v1/builds?filter[app]={aid}&filter[preReleaseVersion.platform]=IOS&sort=-uploadedDate&limit=5').get('data', [])
for b in builds:
    print('build', b['attributes']['version'], b['attributes']['processingState'])
groups = api('GET', f'/v1/apps/{aid}/subscriptionGroups').get('data', [])
for g in groups:
    print('group', g['attributes'], [lo['attributes'] for lo in api('GET', f"/v1/subscriptionGroups/{g['id']}/subscriptionGroupLocalizations").get('data', [])])
subs = []
for g in groups:
    for s in api('GET', f"/v1/subscriptionGroups/{g['id']}/subscriptions").get('data', []):
        subs.append(s)
        av = api('GET', f"/v1/subscriptions/{s['id']}/subscriptionAvailability").get('data')
        sh = api('GET', f"/v1/subscriptions/{s['id']}/appStoreReviewScreenshot").get('data')
        print('subscription', s['attributes']['productId'], s['attributes'].get('state'), '| availability', bool(av), '| review shot', bool(sh), sh and sh['attributes'].get('assetDeliveryState'))
        print('   attrs', {k: v for k, v in s['attributes'].items() if k not in ('productId',)})
        for lo in api('GET', f"/v1/subscriptions/{s['id']}/subscriptionLocalizations").get('data', []):
            print('   loc', lo['attributes'])
        pr = api('GET', f"/v1/subscriptions/{s['id']}/prices?limit=200")
        print('   prices', len(pr.get('data', [])), pr.get('meta'))
iaps = api('GET', f'/v1/apps/{aid}/inAppPurchasesV2?limit=50').get('data', [])
for p in iaps:
    av = api('GET', f"/v2/inAppPurchases/{p['id']}/inAppPurchaseAvailability").get('data')
    sh = api('GET', f"/v2/inAppPurchases/{p['id']}/appStoreReviewScreenshot").get('data')
    print('in-app', p['attributes']['productId'], p['attributes'].get('state'), '| availability', bool(av), '| review shot', bool(sh), sh and sh['attributes'].get('assetDeliveryState'))
    print('   attrs', p['attributes'])
    for lo in api('GET', f"/v2/inAppPurchases/{p['id']}/inAppPurchaseLocalizations").get('data', []):
        print('   loc', lo['attributes'])
    print('   price schedule', 'data' in api('GET', f"/v2/inAppPurchases/{p['id']}/iapPriceSchedule"))

DO = e.get('DO', 'look')
if DO == 'cancel':
    for rs in api('GET', f'/v1/apps/{aid}/reviewSubmissions?filter[state]=WAITING_FOR_REVIEW,IN_REVIEW,READY_FOR_REVIEW&limit=5').get('data', []):
        r = api('PATCH', f"/v1/reviewSubmissions/{rs['id']}", {'data': {'type': 'reviewSubmissions', 'id': rs['id'], 'attributes': {'canceled': True}}})
        print('CANCELED review submission:', r.get('data', {}).get('attributes', {}).get('state') if 'data' in r else 'FAILED')
    sys.exit(0)
if DO not in ('prepare', 'submit'):
    sys.exit(0)

print('================ prepare')
ts = [t['id'] for t in pages('/v1/territories?limit=200')]
ts_no_china = [t for t in ts if t != 'CHN']

if 'data' not in api('GET', f'/v1/apps/{aid}/appAvailabilityV2'):
    ok(api('POST', '/v2/appAvailabilities', {
        'data': {'type': 'appAvailabilities', 'attributes': {'availableInNewTerritories': True},
                 'relationships': {'app': {'data': {'type': 'apps', 'id': aid}},
                                   'territoryAvailabilities': {'data': [{'type': 'territoryAvailabilities', 'id': '${t%s}' % t} for t in ts]}}},
        'included': [{'type': 'territoryAvailabilities', 'id': '${t%s}' % t, 'attributes': {'available': t != 'CHN'},
                      'relationships': {'territory': {'data': {'type': 'territories', 'id': t}}}} for t in ts]}), 'availability in %d countries (China mainland needs its own filings)' % len(ts_no_china))
else:
    print('availability already set')
if not api('GET', f'/v1/appPriceSchedules/{aid}/manualPrices?limit=5').get('data'):
    pts = api('GET', f'/v1/apps/{aid}/appPricePoints?filter[territory]=USA&limit=200').get('data', [])
    free = next((x['id'] for x in pts if float(x['attributes']['customerPrice']) == 0.0), None)
    ok(api('POST', '/v1/appPriceSchedules', {
        'data': {'type': 'appPriceSchedules', 'relationships': {
            'app': {'data': {'type': 'apps', 'id': aid}}, 'baseTerritory': {'data': {'type': 'territories', 'id': 'USA'}},
            'manualPrices': {'data': [{'type': 'appPrices', 'id': '${p0}'}]}}},
        'included': [{'type': 'appPrices', 'id': '${p0}', 'attributes': {'startDate': None},
                      'relationships': {'appPricePoint': {'data': {'type': 'appPricePoints', 'id': free}}}}]}), 'price: free')
else:
    print('price already set')

ver = next((v for v in vs if (v['attributes'].get('appStoreState') or '') in
            ('PREPARE_FOR_SUBMISSION', 'REJECTED', 'METADATA_REJECTED', 'DEVELOPER_REJECTED', 'INVALID_BINARY')), None)
if ver is None:
    # the version before this one is in the store: the next one is opened
    r = api('POST', '/v1/appStoreVersions', {'data': {'type': 'appStoreVersions', 'attributes': {'platform': 'IOS', 'versionString': VER},
            'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}})
    ver = r.get('data')
    print('new version opened:', VER, bool(ver))
if ver is None:
    print('FAILED: no version open for changes')
    sys.exit(0)
first = ver['attributes'].get('versionString') == '1.0'
vid = ver['id']
ok(api('PATCH', f'/v1/appStoreVersions/{vid}', {'data': {'type': 'appStoreVersions', 'id': vid,
   'attributes': {'copyright': '2026 أبو عبد الرحمن الأثري', 'releaseType': 'AFTER_APPROVAL'}}}), 'copyright, release after approval')

want = int(e.get('MIN_BUILD') or 0)
bs = [b for b in builds if b['attributes']['processingState'] == 'VALID' and not b['attributes'].get('expired') and int(b['attributes']['version']) >= want]
build_ok = bool(bs) and ok(api('PATCH', f'/v1/appStoreVersions/{vid}/relationships/build', {'data': {'type': 'builds', 'id': bs[0]['id']}}),
                           'build %s attached' % (bs[0]['attributes']['version'] if bs else ''))
if not bs:
    print('FAILED: no ready build numbered %d or later yet' % want)

for l in api('GET', f'/v1/appStoreVersions/{vid}/appStoreVersionLocalizations').get('data', []):
    loc = l['attributes']['locale']
    # the Arabic page's texts are kept here; the other languages have their own (ledger_store_langs.py)
    at = {'description': rd('description.txt'), 'keywords': rd('keywords.txt'), 'promotionalText': rd('promo.txt'),
          'supportUrl': 'https://t.me/alhsaar4', 'marketingUrl': 'https://www774475437-svg.github.io/smart-ledger/'} if loc.startswith('ar') else {}
    if not first:
        at['whatsNew'] = wn(loc)
    if at:
        ok(api('PATCH', f"/v1/appStoreVersionLocalizations/{l['id']}", {'data': {'type': 'appStoreVersionLocalizations', 'id': l['id'], 'attributes': at}}), 'page texts ' + loc)

# the 6.9-inch pictures (the size Apple asks for), from the store-shots branch of smart-ledger
import glob
files = sorted(glob.glob('shots/*.png'))
for l in api('GET', f'/v1/appStoreVersions/{vid}/appStoreVersionLocalizations').get('data', []):
    if not l['attributes']['locale'].startswith('ar'):
        continue
    sets = api('GET', f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets").get('data', [])
    st = next((x for x in sets if x['attributes']['screenshotDisplayType'] == 'APP_IPHONE_67'), None)
    have = len(api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', [])) if st else 0
    if have >= len(files) or not files:
        print('6.9-inch pictures already there:', have)
        continue
    if st is None:
        st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': 'APP_IPHONE_67'},
                 'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': l['id']}}}}}).get('data')
    else:
        for sh in api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', []):
            api('DELETE', f"/v1/appScreenshots/{sh['id']}")
    up = 0
    for f in files:
        blob = open(f, 'rb').read()
        r = api('POST', '/v1/appScreenshots', {'data': {'type': 'appScreenshots', 'attributes': {'fileName': os.path.basename(f), 'fileSize': len(blob)},
                'relationships': {'appScreenshotSet': {'data': {'type': 'appScreenshotSets', 'id': st['id']}}}}}).get('data')
        if not r:
            continue
        for op in r['attributes']['uploadOperations']:
            q = urllib.request.Request(op['url'], method=op['method'], data=blob[op['offset']:op['offset'] + op['length']],
                                       headers={h['name']: h['value'] for h in op['requestHeaders']})
            urllib.request.urlopen(q, timeout=180).read()
        up += 'error' not in api('PATCH', f"/v1/appScreenshots/{r['id']}", {'data': {'type': 'appScreenshots', 'id': r['id'],
                                 'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(blob).hexdigest()}}})
    print('done: 6.9-inch pictures %d of %d' % (up, len(files)))

# the iPad and Apple Watch pictures: asked for once the build runs on them. On the Arabic page (the first language);
# the other languages show the same ones.
def put_set(lid, kind, paths):
    if not paths:
        print('FAILED: no pictures for', kind)
        return
    sets = api('GET', f"/v1/appStoreVersionLocalizations/{lid}/appScreenshotSets").get('data', [])
    st = next((x for x in sets if x['attributes']['screenshotDisplayType'] == kind), None)
    if st and len(api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', [])) >= len(paths):
        print(kind, 'pictures already there')
        return
    if st is None:
        st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': kind},
                 'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': lid}}}}}).get('data')
    else:
        for sh in api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', []):
            api('DELETE', f"/v1/appScreenshots/{sh['id']}")
    if not st:
        print('FAILED: the set', kind)
        return
    up = 0
    for f in paths:
        blob = open(f, 'rb').read()
        r = api('POST', '/v1/appScreenshots', {'data': {'type': 'appScreenshots', 'attributes': {'fileName': os.path.basename(f), 'fileSize': len(blob)},
                'relationships': {'appScreenshotSet': {'data': {'type': 'appScreenshotSets', 'id': st['id']}}}}}).get('data')
        if not r:
            continue
        for op in r['attributes']['uploadOperations']:
            q = urllib.request.Request(op['url'], method=op['method'], data=blob[op['offset']:op['offset'] + op['length']],
                                       headers={h['name']: h['value'] for h in op['requestHeaders']})
            urllib.request.urlopen(q, timeout=180).read()
        up += 'error' not in api('PATCH', f"/v1/appScreenshots/{r['id']}", {'data': {'type': 'appScreenshots', 'id': r['id'],
                                 'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(blob).hexdigest()}}})
    print('done: %s pictures %d of %d' % (kind, up, len(paths)))


for l in api('GET', f'/v1/appStoreVersions/{vid}/appStoreVersionLocalizations').get('data', []):
    if l['attributes']['locale'].startswith('ar'):
        put_set(l['id'], 'APP_IPAD_PRO_3GEN_129', sorted(glob.glob(D + 'ipad/*.png')))
        wk = open(D + 'watch/kind.txt').read().strip() if os.path.exists(D + 'watch/kind.txt') else 'APP_WATCH_ULTRA'
        put_set(l['id'], wk, sorted(glob.glob(D + 'watch/*.png')))

# the short film of the app (15–30 seconds) for the 6.9-inch display
if os.path.exists(D + 'preview.mp4'):
    film = open(D + 'preview.mp4', 'rb').read()
    for l in api('GET', f'/v1/appStoreVersions/{vid}/appStoreVersionLocalizations').get('data', []):
        if not l['attributes']['locale'].startswith('ar'):
            continue
        sets = api('GET', f"/v1/appStoreVersionLocalizations/{l['id']}/appPreviewSets").get('data', [])
        ps = next((x for x in sets if x['attributes']['previewType'] == 'IPHONE_67'), None)
        if ps and api('GET', f"/v1/appPreviewSets/{ps['id']}/appPreviews").get('data'):
            print('film already there')
            continue
        if ps is None:
            ps = api('POST', '/v1/appPreviewSets', {'data': {'type': 'appPreviewSets', 'attributes': {'previewType': 'IPHONE_67'},
                     'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': l['id']}}}}}).get('data')
        if not ps:
            continue
        r = api('POST', '/v1/appPreviews', {'data': {'type': 'appPreviews', 'attributes': {'fileName': 'preview.mp4', 'fileSize': len(film), 'mimeType': 'video/mp4'},
                'relationships': {'appPreviewSet': {'data': {'type': 'appPreviewSets', 'id': ps['id']}}}}}).get('data')
        if not r:
            continue
        for op in r['attributes']['uploadOperations']:
            q = urllib.request.Request(op['url'], method=op['method'], data=film[op['offset']:op['offset'] + op['length']],
                                       headers={h['name']: h['value'] for h in op['requestHeaders']})
            urllib.request.urlopen(q, timeout=300).read()
        ok(api('PATCH', f"/v1/appPreviews/{r['id']}", {'data': {'type': 'appPreviews', 'id': r['id'],
           'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(film).hexdigest(), 'previewFrameTimeCode': '00:00:09:00'}}}), 'film uploaded')

# Apple's reviewer: the developer's contact as given for his other apps on this account
contact = {k: None for k in ('contactFirstName', 'contactLastName', 'contactPhone', 'contactEmail')}
for other in api('GET', '/v1/apps?limit=50').get('data', []):
    if other['id'] == aid or all(contact.values()):
        continue
    for ov in api('GET', f"/v1/apps/{other['id']}/appStoreVersions?limit=3").get('data', []):
        od = (api('GET', f"/v1/appStoreVersions/{ov['id']}/appStoreReviewDetail").get('data') or {}).get('attributes', {})
        for k in contact:
            contact[k] = contact[k] or od.get(k)
if e.get('PHONE'):
    contact['contactPhone'] = e['PHONE']
print('contact known:', {k: bool(v) for k, v in contact.items()})
attrs = dict({k: v for k, v in contact.items() if v}, demoAccountRequired=False, notes=rd('review_notes.txt'))
rdv = api('GET', f'/v1/appStoreVersions/{vid}/appStoreReviewDetail').get('data')
if rdv:
    ok(api('PATCH', f"/v1/appStoreReviewDetails/{rdv['id']}", {'data': {'type': 'appStoreReviewDetails', 'id': rdv['id'], 'attributes': attrs}}), 'review contact and notes')
else:
    ok(api('POST', '/v1/appStoreReviewDetails', {'data': {'type': 'appStoreReviewDetails', 'attributes': attrs,
       'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}}), 'review contact and notes')

shot = open(D + 'review.png', 'rb').read()


def upload(kind, rel_name, rel_type, rid):
    r = api('POST', f'/v1/{kind}', {'data': {'type': kind, 'attributes': {'fileName': 'review.png', 'fileSize': len(shot)},
            'relationships': {rel_name: {'data': {'type': rel_type, 'id': rid}}}}}).get('data')
    if not r:
        return False
    for op in r['attributes']['uploadOperations']:
        q = urllib.request.Request(op['url'], method=op['method'], data=shot[op['offset']:op['offset'] + op['length']],
                                   headers={h['name']: h['value'] for h in op['requestHeaders']})
        urllib.request.urlopen(q, timeout=180).read()
    return 'error' not in api('PATCH', f"/v1/{kind}/{r['id']}", {'data': {'type': kind, 'id': r['id'],
                              'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(shot).hexdigest()}}})


note = 'Settings > «عضوية دفتر الحسابات» (Smart Ledger membership). Free up to 100 people and 350 entries; the subscription removes the limits.'
for s in subs:
    pid = s['attributes']['productId']
    api('PATCH', f"/v1/subscriptions/{s['id']}", {'data': {'type': 'subscriptions', 'id': s['id'], 'attributes': {'reviewNote': note}}})
    if not api('GET', f"/v1/subscriptions/{s['id']}/subscriptionAvailability").get('data'):
        ok(api('POST', '/v1/subscriptionAvailabilities', {'data': {'type': 'subscriptionAvailabilities', 'attributes': {'availableInNewTerritories': True},
           'relationships': {'subscription': {'data': {'type': 'subscriptions', 'id': s['id']}},
                             'availableTerritories': {'data': [{'type': 'territories', 'id': t} for t in ts_no_china]}}}}), 'availability ' + pid)
    if not api('GET', f"/v1/subscriptions/{s['id']}/subscriptionLocalizations").get('data'):
        yr = 'yearly' in pid
        ok(api('POST', '/v1/subscriptionLocalizations', {'data': {'type': 'subscriptionLocalizations', 'attributes': {'locale': 'ar-SA',
           'name': 'الاشتراك السنوي' if yr else 'الاشتراك الشهري', 'description': 'قيود وأشخاص بلا حدّ في دفترك لمدة ' + ('سنة' if yr else 'شهر')},
           'relationships': {'subscription': {'data': {'type': 'subscriptions', 'id': s['id']}}}}}), 'name and description ' + pid)
    old = api('GET', f"/v1/subscriptions/{s['id']}/appStoreReviewScreenshot").get('data')
    if old and (old['attributes'].get('assetDeliveryState') or {}).get('state') == 'FAILED':
        api('DELETE', f"/v1/subscriptionAppStoreReviewScreenshots/{old['id']}")
        old = None
    if not old:
        print(('done: ' if upload('subscriptionAppStoreReviewScreenshots', 'subscription', 'subscriptions', s['id']) else 'FAILED: ') + 'review picture ' + pid)
for p in iaps:
    pid = p['attributes']['productId']
    api('PATCH', f"/v2/inAppPurchases/{p['id']}", {'data': {'type': 'inAppPurchases', 'id': p['id'],
        'attributes': {'reviewNote': 'One-time optional support (tip) on the membership page; it unlocks nothing.'}}})
    if not api('GET', f"/v2/inAppPurchases/{p['id']}/inAppPurchaseAvailability").get('data'):
        ok(api('POST', '/v1/inAppPurchaseAvailabilities', {'data': {'type': 'inAppPurchaseAvailabilities', 'attributes': {'availableInNewTerritories': True},
           'relationships': {'inAppPurchase': {'data': {'type': 'inAppPurchases', 'id': p['id']}},
                             'availableTerritories': {'data': [{'type': 'territories', 'id': t} for t in ts_no_china]}}}}), 'availability ' + pid)
    if not api('GET', f"/v2/inAppPurchases/{p['id']}/inAppPurchaseLocalizations").get('data'):
        ok(api('POST', '/v1/inAppPurchaseLocalizations', {'data': {'type': 'inAppPurchaseLocalizations', 'attributes': {'locale': 'ar-SA',
           'name': 'دعم الدفتر', 'description': 'دعم مرة واحدة لتطوير دفتر الحسابات'},
           'relationships': {'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': p['id']}}}}}), 'name and description ' + pid)
    old = api('GET', f"/v2/inAppPurchases/{p['id']}/appStoreReviewScreenshot").get('data')
    if old and (old['attributes'].get('assetDeliveryState') or {}).get('state') == 'FAILED':
        api('DELETE', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{old['id']}")
        old = None
    if not old:
        print(('done: ' if upload('inAppPurchaseAppStoreReviewScreenshots', 'inAppPurchaseV2', 'inAppPurchases', p['id']) else 'FAILED: ') + 'review picture ' + pid)

if DO != 'submit':
    sys.exit(0)
print('================ submit')
if not build_ok:
    print('FAILED: not sent, the build is not attached')
    sys.exit(0)
rs = api('GET', f'/v1/apps/{aid}/reviewSubmissions?filter[state]=READY_FOR_REVIEW,UNRESOLVED_ISSUES&limit=5').get('data', [])
sub = rs[0] if rs else api('POST', '/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'},
                           'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}}).get('data')
if not sub:
    print('FAILED: the review request could not be opened')
    sys.exit(0)
if not api('GET', f"/v1/reviewSubmissions/{sub['id']}/items").get('data'):
    if not ok(api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
            'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': sub['id']}},
            'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}}), 'version added to the review request'):
        sys.exit(0)
# the first subscriptions and in-app purchases go to review together with this version
for s in subs:
    if s['attributes'].get('state') in ('READY_TO_SUBMIT', 'MISSING_METADATA', 'DEVELOPER_ACTION_NEEDED', 'REJECTED'):
        ok(api('POST', '/v1/subscriptionSubmissions', {'data': {'type': 'subscriptionSubmissions', 'relationships': {
            'subscription': {'data': {'type': 'subscriptions', 'id': s['id']}}}}}), 'subscription sent with the version: ' + s['attributes']['productId'])
for p in iaps:
    if p['attributes'].get('state') in ('READY_TO_SUBMIT', 'MISSING_METADATA', 'DEVELOPER_ACTION_NEEDED', 'REJECTED'):
        ok(api('POST', '/v1/inAppPurchaseSubmissions', {'data': {'type': 'inAppPurchaseSubmissions', 'relationships': {
            'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': p['id']}}}}}), 'in-app sent with the version: ' + p['attributes']['productId'])
r = api('PATCH', f"/v1/reviewSubmissions/{sub['id']}", {'data': {'type': 'reviewSubmissions', 'id': sub['id'], 'attributes': {'submitted': True}}})
print('SENT TO APPLE REVIEW:', r['data']['attributes'].get('state') if 'data' in r else 'FAILED')
