"""The App Store page of the app through the App Store Connect API: what is there, and what is still missing."""
import json, os, time, urllib.request, urllib.error
import jwt

e = os.environ
_tok = {'v': None, 'at': 0}


def token():
    # Apple's token lives twenty minutes: a long run makes a new one every ten, so nothing fails midway
    now = int(time.time())
    if _tok['v'] is None or now - _tok['at'] > 600:
        _tok['v'] = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 1100, 'aud': 'appstoreconnect-v1'},
                               e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})
        _tok['at'] = now
    return _tok['v']



def api(method, path, body=None):
    req = urllib.request.Request('https://api.appstoreconnect.apple.com' + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={'Authorization': 'Bearer ' + token(), 'Content-Type': 'application/json'})
    try:
        r = urllib.request.urlopen(req, timeout=60).read()
        return json.loads(r) if r else {}
    except urllib.error.HTTPError as x:
        msg = x.read().decode()[:4000]
        print('HTTP', x.code, method, path.split('?')[0], msg)
        return {'error': x.code, 'msg': msg}


def has(v):
    return bool(v)


app = api('GET', '/v1/apps?filter[bundleId]=com.abualathari.smartMushaf')['data'][0]
aid = app['id']
A = app['attributes']
print('app:', A['name'], '| primaryLocale', A.get('primaryLocale'), '| contentRights', A.get('contentRightsDeclaration'))

for inf in api('GET', f'/v1/apps/{aid}/appInfos').get('data', []):
    a = inf['attributes']
    print('appInfo state', a.get('state') or a.get('appStoreState'), '| ageRating', a.get('appStoreAgeRating'))
    r = api('GET', f"/v1/appInfos/{inf['id']}?include=primaryCategory,secondaryCategory")
    rel = r.get('data', {}).get('relationships', {})
    print('  categories', (rel.get('primaryCategory', {}).get('data') or {}).get('id'), (rel.get('secondaryCategory', {}).get('data') or {}).get('id'))
    for l in api('GET', f"/v1/appInfos/{inf['id']}/appInfoLocalizations").get('data', []):
        la = l['attributes']
        print('  info', la['locale'], '| name', la.get('name'), '| subtitle', la.get('subtitle'), '| privacyUrl', la.get('privacyPolicyUrl'))
    ar = api('GET', f"/v1/appInfos/{inf['id']}/ageRatingDeclaration").get('data')
    if ar:
        unset = [k for k, v in ar['attributes'].items() if v is None]
        print('  age rating answers missing:', unset)

for v in api('GET', f'/v1/apps/{aid}/appStoreVersions?limit=5').get('data', []):
    a = v['attributes']
    print('version', a['versionString'], a['platform'], a.get('appStoreState') or a.get('appVersionState'), '| release', a.get('releaseType'), '| copyright', a.get('copyright'))
    b = api('GET', f"/v1/appStoreVersions/{v['id']}/build").get('data')
    print('  build attached:', b and b['attributes']['version'])
    rd = api('GET', f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail").get('data')
    if rd:
        ra = rd['attributes']
        print('  review detail:', {k: has(ra.get(k)) for k in ('contactFirstName', 'contactLastName', 'contactPhone', 'contactEmail', 'notes')}, '| demo needed', ra.get('demoAccountRequired'))
    else:
        print('  review detail: none')
    for l in api('GET', f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations").get('data', []):
        la = l['attributes']
        print('  page', la['locale'], {k: len(la.get(k) or '') for k in ('description', 'keywords', 'promotionalText', 'whatsNew')}, '| support', la.get('supportUrl'), '| marketing', la.get('marketingUrl'))
        for s in api('GET', f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets?include=appScreenshots").get('data', []):
            n = len((s.get('relationships', {}).get('appScreenshots', {}).get('data')) or [])
            print('    screenshots', s['attributes']['screenshotDisplayType'], n)

p = api('GET', f'/v1/apps/{aid}/appPriceSchedule')
print('price schedule set:', 'data' in p)
av = api('GET', f'/v2/appAvailabilities/{aid}')
if 'data' not in av:
    av = api('GET', f'/v1/apps/{aid}/appAvailabilityV2')
print('availability set:', 'data' in av)
for b in api('GET', f'/v1/builds?filter[app]={aid}&sort=-uploadedDate&limit=4').get('data', []):
    ba = b['attributes']
    print('build', ba['version'], ba['processingState'], '| encryption answered', ba.get('usesNonExemptEncryption') is not None, '| expired', ba.get('expired'))
for s in api('GET', f'/v1/apps/{aid}/reviewSubmissions?limit=5').get('data', []):
    print('review submission', s['attributes'].get('state'), s['attributes'].get('submittedDate'))

# ======================= filling the page (DO=prepare) and sending it to review (DO=submit) =======================
import glob, hashlib, sys

DO = e.get('DO', 'look')
if DO not in ('prepare', 'submit'):
    sys.exit(0)
SITE = 'https://tibyanalquran.com/'


def rd(name):
    return open('tool/store/' + name, encoding='utf-8').read().strip()


def ok(r, what):
    good = 'error' not in r
    print(('done: ' if good else 'FAILED: ') + what)
    return good


print('================ prepare')
ok(api('PATCH', f'/v1/apps/{aid}', {'data': {'type': 'apps', 'id': aid, 'attributes': {'contentRightsDeclaration': 'USES_THIRD_PARTY_CONTENT'}}}), 'content rights')

infs = api('GET', f'/v1/apps/{aid}/appInfos')['data']
# the app info that can still change (the one of the version being prepared), not the one already on sale
inf = next((i for i in infs if (i['attributes'].get('state') or i['attributes'].get('appStoreState') or '') not in
            ('READY_FOR_DISTRIBUTION', 'READY_FOR_SALE')), infs[0])
ok(api('PATCH', f"/v1/appInfos/{inf['id']}", {'data': {'type': 'appInfos', 'id': inf['id'], 'relationships': {
    'primaryCategory': {'data': {'type': 'appCategories', 'id': 'REFERENCE'}},
    'secondaryCategory': {'data': {'type': 'appCategories', 'id': 'EDUCATION'}}}}}), 'categories')
for l in api('GET', f"/v1/appInfos/{inf['id']}/appInfoLocalizations").get('data', []):
    ok(api('PATCH', f"/v1/appInfoLocalizations/{l['id']}", {'data': {'type': 'appInfoLocalizations', 'id': l['id'],
       'attributes': {'privacyPolicyUrl': SITE + 'privacy.html', 'privacyPolicyText': rd('privacy_text.txt')}}}), 'privacy policy ' + l['attributes']['locale'])

# age rating: nothing of any of it is in the app
ar = api('GET', f"/v1/appInfos/{inf['id']}/ageRatingDeclaration").get('data')
if ar:
    skip = ('kidsAgeBand', 'gracRatingClassificationNumber', 'developerAgeRatingInfoUrl', 'koreaAgeRatingOverride', 'ageRatingOverride', 'ageRatingOverrideV2')
    left = [k for k, v in ar['attributes'].items() if v is None and k not in skip]
    # each answer is either a yes/no or a level; a trial with a level tells which, then all go in one request
    U = f"https://api.appstoreconnect.apple.com/v1/ageRatingDeclarations/{ar['id']}"
    H = {'Authorization': 'Bearer ' + token(), 'Content-Type': 'application/json'}
    ans = {}
    for k in left:
        req = urllib.request.Request(U, method='PATCH', headers=H,
                                     data=json.dumps({'data': {'type': 'ageRatingDeclarations', 'id': ar['id'], 'attributes': {k: 'NONE'}}}).encode())
        try:
            urllib.request.urlopen(req, timeout=60).read()
            ans[k] = 'NONE'
        except urllib.error.HTTPError as x:
            ans[k] = False if 'ATTRIBUTE.TYPE' in x.read().decode() else 'NONE'
    ok(api('PATCH', f"/v1/ageRatingDeclarations/{ar['id']}", {'data': {'type': 'ageRatingDeclarations', 'id': ar['id'], 'attributes': ans}}), 'age rating (%d answers)' % len(ans))

# availability in every country, free
if 'data' not in api('GET', f'/v1/apps/{aid}/appAvailabilityV2'):
    ts = []
    nxt = '/v1/territories?limit=200'
    while nxt:
        r = api('GET', nxt)
        ts += [t['id'] for t in r.get('data', [])]
        nxt = (r.get('links', {}).get('next') or '').replace('https://api.appstoreconnect.apple.com', '') or None
    ok(api('POST', '/v2/appAvailabilities', {
        'data': {'type': 'appAvailabilities', 'attributes': {'availableInNewTerritories': True},
                 'relationships': {'app': {'data': {'type': 'apps', 'id': aid}},
                                   'territoryAvailabilities': {'data': [{'type': 'territoryAvailabilities', 'id': '${t%s}' % t} for t in ts]}}},
        'included': [{'type': 'territoryAvailabilities', 'id': '${t%s}' % t, 'attributes': {'available': True},
                      'relationships': {'territory': {'data': {'type': 'territories', 'id': t}}}} for t in ts]}), 'availability in %d countries' % len(ts))
# China mainland asks for filings of its own (a security assessment, an ICP number): the first version goes out without it
nxt = f'/v2/appAvailabilities/{aid}/territoryAvailabilities?include=territory&limit=200'
while nxt:
    r = api('GET', nxt)
    for t in r.get('data', []):
        if (t.get('relationships', {}).get('territory', {}).get('data') or {}).get('id') == 'CHN' and t['attributes'].get('available'):
            ok(api('PATCH', f"/v1/territoryAvailabilities/{t['id']}", {'data': {'type': 'territoryAvailabilities', 'id': t['id'], 'attributes': {'available': False}}}), 'China mainland left out')
    nxt = (r.get('links', {}).get('next') or '').replace('https://api.appstoreconnect.apple.com', '') or None
mp = api('GET', f'/v1/appPriceSchedules/{aid}/manualPrices?limit=5')
if not mp.get('data'):
    pts = api('GET', f'/v1/apps/{aid}/appPricePoints?filter[territory]=USA&limit=200').get('data', [])
    free = next((x['id'] for x in pts if float(x['attributes']['customerPrice']) == 0.0), None)
    if free:
        ok(api('POST', '/v1/appPriceSchedules', {
            'data': {'type': 'appPriceSchedules', 'relationships': {
                'app': {'data': {'type': 'apps', 'id': aid}}, 'baseTerritory': {'data': {'type': 'territories', 'id': 'USA'}},
                'manualPrices': {'data': [{'type': 'appPrices', 'id': '${p0}'}]}}},
            'included': [{'type': 'appPrices', 'id': '${p0}', 'attributes': {'startDate': None},
                          'relationships': {'appPricePoint': {'data': {'type': 'appPricePoints', 'id': free}}}}]}), 'price: free')
    else:
        print('FAILED: the free price point was not found')
else:
    print('price already set')

vs = api('GET', f'/v1/apps/{aid}/appStoreVersions?filter[platform]=IOS&limit=5')['data']
ver = next((v for v in vs
            if (v['attributes'].get('appStoreState') or '') in ('PREPARE_FOR_SUBMISSION', 'REJECTED', 'METADATA_REJECTED', 'DEVELOPER_REJECTED', 'INVALID_BINARY')), None)
if ver is None and e.get('NEW_VERSION'):
    # the app is out: an update opens a new version
    ver = api('POST', '/v1/appStoreVersions', {'data': {'type': 'appStoreVersions', 'attributes': {'platform': 'IOS', 'versionString': e['NEW_VERSION']},
              'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}}).get('data')
    print(('done: ' if ver else 'FAILED: ') + 'new version ' + e['NEW_VERSION'])
if ver is None:
    print('FAILED: no version open for changes')
    sys.exit(0)
vid = ver['id']
# a version already open takes the number of the build that will go in it (a build enters only the version of its own number)
if e.get('NEW_VERSION') and ver['attributes'].get('versionString') != e['NEW_VERSION']:
    ok(api('PATCH', f'/v1/appStoreVersions/{vid}', {'data': {'type': 'appStoreVersions', 'id': vid,
       'attributes': {'versionString': e['NEW_VERSION']}}}), 'version renamed from %s to %s' % (ver['attributes'].get('versionString'), e['NEW_VERSION']))
ok(api('PATCH', f'/v1/appStoreVersions/{vid}', {'data': {'type': 'appStoreVersions', 'id': vid,
   'attributes': {'copyright': '2026 أبو عبد الرحمن الأثري', 'releaseType': 'AFTER_APPROVAL'}}}), 'copyright and release after approval')

# the newest build that is ready; only an iPhone-only one when WANT_BUILD says which is the first such build
want = int(e.get('MIN_BUILD') or 0)
bs = [b for b in api('GET', f'/v1/builds?filter[app]={aid}&sort=-uploadedDate&limit=6').get('data', [])
      if b['attributes']['processingState'] == 'VALID' and not b['attributes'].get('expired') and int(b['attributes']['version']) >= want]
build_ok = False
# the very build asked for comes first: a later trial build (TestFlight) never takes the place of the store's
bs.sort(key=lambda b: int(b['attributes']['version']) != want)
if bs:
    build_ok = ok(api('PATCH', f'/v1/appStoreVersions/{vid}/relationships/build', {'data': {'type': 'builds', 'id': bs[0]['id']}}), 'build ' + bs[0]['attributes']['version'] + ' attached')
else:
    print('FAILED: no ready build numbered %d or later yet' % want)

# the name and the line under it, so whoever searches «القرآن الكريم» or «Quran» finds the app
if os.path.exists('tool/store/name.txt'):
    for i2 in api('GET', f'/v1/apps/{aid}/appInfos')['data']:
        if (i2['attributes'].get('state') or i2['attributes'].get('appStoreState') or '') in ('READY_FOR_DISTRIBUTION', 'READY_FOR_SALE'):
            continue
        for l in api('GET', f"/v1/appInfos/{i2['id']}/appInfoLocalizations").get('data', []):
            if not l['attributes']['locale'].startswith('ar'):
                continue  # the other languages have their own name and line, written by world.yml
            ok(api('PATCH', f"/v1/appInfoLocalizations/{l['id']}", {'data': {'type': 'appInfoLocalizations', 'id': l['id'],
               'attributes': {'name': rd('name.txt'), 'subtitle': rd('subtitle.txt')}}}), 'name and subtitle ' + l['attributes']['locale'])

for l in api('GET', f'/v1/appStoreVersions/{vid}/appStoreVersionLocalizations').get('data', []):
    lid = l['id']
    if not l['attributes']['locale'].startswith('ar'):
        continue  # the Arabic page only: every other language's words and pictures are world.yml's
    ok(api('PATCH', f'/v1/appStoreVersionLocalizations/{lid}', {'data': {'type': 'appStoreVersionLocalizations', 'id': lid, 'attributes': {
        'description': rd('description.txt'), 'keywords': rd('keywords.txt'), 'promotionalText': rd('promo.txt'),
        'supportUrl': SITE + 'support.html', 'marketingUrl': SITE}}}), 'page texts ' + l['attributes']['locale'])
    if os.path.exists('tool/store/whatsnew.txt') and any(x['attributes'].get('appStoreState') in ('READY_FOR_SALE', 'READY_FOR_DISTRIBUTION') for x in vs):
        ok(api('PATCH', f'/v1/appStoreVersionLocalizations/{lid}', {'data': {'type': 'appStoreVersionLocalizations', 'id': lid,
           'attributes': {'whatsNew': rd('whatsnew.txt')}}}), 'what is new ' + l['attributes']['locale'])
    import glob
    groups = [('APP_IPHONE_67', sorted(glob.glob('art/phone_*.png'))), ('APP_IPAD_PRO_3GEN_129', sorted(glob.glob('art/ipad_*.png')))]
    wf = sorted(glob.glob('art/watch_*.png'))
    if wf:  # the watch pictures: the kind follows the simulator's screen size
        from PIL import Image
        wk = {(416, 496): 'APP_WATCH_SERIES_10', (410, 502): 'APP_WATCH_ULTRA', (422, 514): 'APP_WATCH_ULTRA',
              (396, 484): 'APP_WATCH_SERIES_7', (368, 448): 'APP_WATCH_SERIES_4'}.get(Image.open(wf[0]).size)
        print('watch pictures', Image.open(wf[0]).size, wk)
        if wk:
            groups.append((wk, wf))
    if not groups[0][1]:  # the older pictures, when the new ones are not made
        files = [ln.strip() for ln in open('tool/store/shots.txt') if ln.strip() and not ln.startswith('#')] if os.path.exists('tool/store/shots.txt') else []
        groups[0] = ('APP_IPHONE_67', ['shots/' + f for f in files if os.path.exists('shots/' + f)])
    for kind, files in groups:
        if not files:
            print('no pictures for', kind)
            continue
        sets = api('GET', f'/v1/appStoreVersionLocalizations/{lid}/appScreenshotSets').get('data', [])
        st = next((s for s in sets if s['attributes']['screenshotDisplayType'] == kind), None)
        if st:  # start clean so that the order is ours
            for sh in api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', []):
                api('DELETE', f"/v1/appScreenshots/{sh['id']}")
        else:
            st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': kind},
                     'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': lid}}}}}).get('data')
        if not st:
            print('FAILED: the pictures set', kind)
            continue
        up = 0
        for f in files:
            from PIL import Image
            import io
            buf = io.BytesIO()
            Image.open(f).convert('RGB').save(buf, 'PNG')  # no transparency in store pictures
            blob = buf.getvalue()
            r = api('POST', '/v1/appScreenshots', {'data': {'type': 'appScreenshots', 'attributes': {'fileName': os.path.basename(f), 'fileSize': len(blob)},
                    'relationships': {'appScreenshotSet': {'data': {'type': 'appScreenshotSets', 'id': st['id']}}}}}).get('data')
            if not r:
                continue
            for op in r['attributes']['uploadOperations']:
                q = urllib.request.Request(op['url'], method=op['method'], data=blob[op['offset']:op['offset'] + op['length']],
                                           headers={h['name']: h['value'] for h in op['requestHeaders']})
                urllib.request.urlopen(q, timeout=180).read()
            c = api('PATCH', f"/v1/appScreenshots/{r['id']}", {'data': {'type': 'appScreenshots', 'id': r['id'],
                    'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(blob).hexdigest()}}})
            up += 'error' not in c
        print('done: pictures uploaded %d of %d (%s)' % (up, len(files), kind))
    # the short films of the app (app previews): up to three for the phone, three for the iPad
    import time
    for ptype, films in (('IPHONE_67', sorted(glob.glob('art/preview*.mp4'))), ('IPAD_PRO_3GEN_129', sorted(glob.glob('art/ipad_preview*.mp4')))):
        # pictures only on the store page, no films: whatever films the version carried over are taken off
        films = []
        sets = api('GET', f'/v1/appStoreVersionLocalizations/{lid}/appPreviewSets').get('data', [])
        ps = next((s for s in sets if s['attributes']['previewType'] == ptype), None)
        if not films:
            if ps:
                gone = 0
                for pv in api('GET', f"/v1/appPreviewSets/{ps['id']}/appPreviews").get('data', []):
                    api('DELETE', f"/v1/appPreviews/{pv['id']}")
                    gone += 1
                print('done: films taken off', ptype, gone)
            continue
        if ps:
            for pv in api('GET', f"/v1/appPreviewSets/{ps['id']}/appPreviews").get('data', []):
                api('DELETE', f"/v1/appPreviews/{pv['id']}")
        else:
            ps = api('POST', '/v1/appPreviewSets', {'data': {'type': 'appPreviewSets', 'attributes': {'previewType': ptype},
                     'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': lid}}}}}).get('data')
        if not ps:
            print('FAILED: the films set', ptype)
            continue
        made = []
        for f in films:
            blob = open(f, 'rb').read()
            r = api('POST', '/v1/appPreviews', {'data': {'type': 'appPreviews', 'attributes': {'fileName': os.path.basename(f), 'fileSize': len(blob),
                    'mimeType': 'video/mp4', 'previewFrameTimeCode': '00:00:03:00'},
                    'relationships': {'appPreviewSet': {'data': {'type': 'appPreviewSets', 'id': ps['id']}}}}}).get('data')
            if not r:
                print('FAILED: the film', f)
                continue
            for op in r['attributes']['uploadOperations']:
                q = urllib.request.Request(op['url'], method=op['method'], data=blob[op['offset']:op['offset'] + op['length']],
                                           headers={h['name']: h['value'] for h in op['requestHeaders']})
                urllib.request.urlopen(q, timeout=300).read()
            api('PATCH', f"/v1/appPreviews/{r['id']}", {'data': {'type': 'appPreviews', 'id': r['id'],
                'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(blob).hexdigest()}}})
            made.append((f, r['id']))
        for f, rid in made:  # Apple prepares each film before the version can be sent
            for _ in range(40):
                st = ((api('GET', f"/v1/appPreviews/{rid}").get('data') or {}).get('attributes', {}).get('assetDeliveryState') or {})
                if st.get('state') in ('COMPLETE', 'FAILED'):
                    break
                time.sleep(20)
            print('film:', ptype, os.path.basename(f), st.get('state'), st.get('errors') or '')

# who Apple's reviewer can reach: the same contact already given for TestFlight
bd = (api('GET', f'/v1/apps/{aid}/betaAppReviewDetail').get('data') or {}).get('attributes', {})
contact = {k: bd.get(k) for k in ('contactFirstName', 'contactLastName', 'contactPhone', 'contactEmail')}
if not all(contact.values()):
    # the same developer's contact as already given to Apple for his other app on this account
    for other in api('GET', '/v1/apps?limit=50').get('data', []):
        if other['id'] == aid or all(contact.values()):
            continue
        for ov in api('GET', f"/v1/apps/{other['id']}/appStoreVersions?limit=3").get('data', []):
            od = (api('GET', f"/v1/appStoreVersions/{ov['id']}/appStoreReviewDetail").get('data') or {}).get('attributes', {})
            for k in contact:
                contact[k] = contact[k] or od.get(k)
            if all(contact.values()):
                break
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

if DO == 'submit' and e.get('DROP_TV') == '1':
    # Apple asks for the tvOS privacy text, and the shared app info is locked while the Mac version is in review:
    # the unsent Apple TV page is taken away for now (its build stays) so the iPhone version can go; it is opened again later.
    for v in api('GET', f'/v1/apps/{aid}/appStoreVersions?filter[platform]=TV_OS&limit=3').get('data', []):
        if v['attributes'].get('appStoreState') == 'PREPARE_FOR_SUBMISSION':
            ok(api('DELETE', f"/v1/appStoreVersions/{v['id']}"), 'unsent Apple TV page set aside ' + v['attributes']['versionString'])

if DO == 'submit':
    print('================ submit')
    if not build_ok:
        print('FAILED: not sent, the build is not attached')
        sys.exit(0)
    subs = api('GET', f'/v1/apps/{aid}/reviewSubmissions?filter[state]=READY_FOR_REVIEW,UNRESOLVED_ISSUES&filter[platform]=IOS&limit=5').get('data', [])
    sub = subs[0] if subs else api('POST', '/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'},
                                   'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}}).get('data')
    if not sub:
        print('FAILED: the review request could not be opened')
        sys.exit(0)
    items = api('GET', f"/v1/reviewSubmissions/{sub['id']}/items").get('data', [])
    if not items:
        it = api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
            'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': sub['id']}},
            'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
        if 'error' in it:
            print('FAILED: the version could not be added to the review request (see the reason above)')
            sys.exit(0)
    for i in items:  # a version sent back by the reviewer goes again once what he asked for is marked as mended
        if i['attributes'].get('state') == 'REJECTED':
            ok(api('PATCH', f"/v1/reviewSubmissionItems/{i['id']}", {'data': {'type': 'reviewSubmissionItems', 'id': i['id'], 'attributes': {'resolved': True}}}), 'what the reviewer asked for is marked as mended')
    if e.get('WITH_SUPPORT') == '1':
        # the first articles for sale go in the same request as the version (Apple's rule): each one's draft is an item of it
        have = {((x.get('relationships') or {}).get('inAppPurchaseVersion') or {}).get('data', {}).get('id')
                for x in api('GET', f"/v1/reviewSubmissions/{sub['id']}/items?include=inAppPurchaseVersion&limit=200").get('data', []) if ((x.get('relationships') or {}).get('inAppPurchaseVersion') or {}).get('data')}
        left = 0
        for p in api('GET', f'/v1/apps/{aid}/inAppPurchasesV2?limit=200').get('data', []):
            if not p['attributes']['productId'].startswith('tibyan_support_') or p['attributes'].get('state') == 'APPROVED':
                continue
            dv = next((x for x in api('GET', f"/v2/inAppPurchases/{p['id']}/versions?limit=20").get('data', [])
                       if x['attributes'].get('state') in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'READY_FOR_REVIEW')), None)
            if dv and dv['id'] in have:
                continue
            good = bool(dv) and ok(api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
                'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': sub['id']}},
                'inAppPurchaseVersion': {'data': {'type': 'inAppPurchaseVersions', 'id': dv['id']}}}}}), p['attributes']['productId'] + ' added to the request')
            if not dv:
                print('FAILED: no draft of', p['attributes']['productId'])
            left += not good
        if left:
            print('FAILED: not sent, %d articles are not in the request' % left)
            sys.exit(0)
    for k in range(20):  # the pictures just uploaded take Apple some minutes to make ready
        r = api('PATCH', f"/v1/reviewSubmissions/{sub['id']}", {'data': {'type': 'reviewSubmissions', 'id': sub['id'], 'attributes': {'submitted': True}}})
        if 'data' in r or 'try again later' not in str(r.get('msg')):
            break
        time.sleep(30)
    print('SENT TO APPLE REVIEW:', r['data']['attributes'].get('state') if 'data' in r else 'FAILED')
