"""صفحة «ترجمة المسجد» في متجر أبل عبر App Store Connect API، بكل اللغات:
DO=look يعرض الحال، DO=prepare يملأ كل شيء (الأسماء، الأوصاف، الكلمات المفتاحية، الصور، الفيديو، التصنيف، العمر،
السعر، الدول، بيانات المراجِع، النسخة)، DO=submit يملأ ثم يرسل إلى مراجعة أبل للنشر العام.

النصوص من masjid/tool/store/listing.py، والصور والفيديو من فرع store-media (في ./media)."""
import glob, hashlib, json, os, sys, time, urllib.error, urllib.request

import jwt

sys.path.insert(0, 'masjid/tool/store')
from listing import L, LOC  # noqa: E402

e = os.environ
tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1100, 'aud': 'appstoreconnect-v1'},
                 e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})
DO = e.get('DO', 'look')
# رقم النسخة من ملف التطبيق نفسه، فلا يُنسى تحديثه هنا
try:
    VERSION = e.get('VERSION') or next(l.split(':', 1)[1].strip().split('+')[0]
                                       for l in open('masjid/pubspec.yaml') if l.startswith('version:'))
except Exception:
    VERSION = '1.4.1'
BUNDLE = 'com.abualathari.masjidTranslate'
SITE = 'https://www774475437-svg.github.io/masjid-translate/'
OPEN = ('PREPARE_FOR_SUBMISSION', 'REJECTED', 'METADATA_REJECTED', 'DEVELOPER_REJECTED', 'INVALID_BINARY')
M = 'media'


def api(method, path, body=None):
    req = urllib.request.Request('https://api.appstoreconnect.apple.com' + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'})
    try:
        r = urllib.request.urlopen(req, timeout=90).read()
        return json.loads(r) if r else {}
    except urllib.error.HTTPError as x:
        msg = x.read().decode()[:12000]
        print('HTTP', x.code, method, path.split('?')[0], msg[:600])
        return {'error': x.code, 'msg': msg}


def ok(r, what):
    good = 'error' not in r
    print(('done: ' if good else 'FAILED: ') + what, flush=True)
    return good


def pages(path):
    out = []
    while path:
        r = api('GET', path)
        out += r.get('data', [])
        path = (r.get('links', {}).get('next') or '').replace('https://api.appstoreconnect.apple.com', '') or None
    return out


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


app = api('GET', f'/v1/apps?filter[bundleId]={BUNDLE}')['data'][0]
aid = app['id']
print('app:', app['attributes']['name'], aid, app['attributes'].get('primaryLocale'))
vs = api('GET', f'/v1/apps/{aid}/appStoreVersions?limit=10')['data']
for v in vs:
    print('version', v['attributes']['versionString'], v['attributes'].get('appStoreState'))
builds = api('GET', f'/v1/builds?filter[app]={aid}&filter[preReleaseVersion.version]={VERSION}&sort=-uploadedDate&limit=10').get('data', [])
for b in builds:
    print('build', VERSION, b['attributes']['version'], b['attributes']['processingState'])
for rs in api('GET', f'/v1/apps/{aid}/reviewSubmissions?limit=5').get('data', []):
    print('submission', rs['attributes'].get('state'), rs['attributes'].get('submittedDate'))
for lang in L:
    print(f'  media {lang}: {len(glob.glob(f"{M}/{lang}/apple/*.png"))} pictures, film {os.path.exists(f"{M}/{lang}/video/preview-886x1920.mp4")}')
if DO not in ('prepare', 'submit'):
    sys.exit(0)

print('================ prepare')
# الدول: كل الدول إلا الصين القارية (تحتاج تراخيص خاصة)، والسعر مجاني
ts = [t['id'] for t in pages('/v1/territories?limit=200')]
if 'data' not in api('GET', f'/v1/apps/{aid}/appAvailabilityV2'):
    ok(api('POST', '/v2/appAvailabilities', {
        'data': {'type': 'appAvailabilities', 'attributes': {'availableInNewTerritories': True},
                 'relationships': {'app': {'data': {'type': 'apps', 'id': aid}},
                                   'territoryAvailabilities': {'data': [{'type': 'territoryAvailabilities', 'id': '${t%s}' % t} for t in ts]}}},
        'included': [{'type': 'territoryAvailabilities', 'id': '${t%s}' % t, 'attributes': {'available': t != 'CHN'},
                      'relationships': {'territory': {'data': {'type': 'territories', 'id': t}}}} for t in ts]}), 'available in %d countries' % (len(ts) - 1))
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
ok(api('PATCH', f'/v1/apps/{aid}', {'data': {'type': 'apps', 'id': aid, 'attributes': {'contentRightsDeclaration': 'DOES_NOT_USE_THIRD_PARTY_CONTENT'}}}),
   'content rights')

# معلومات التطبيق: التصنيف، والعمر، والاسم والعنوان الفرعي لكل لغة
infos = api('GET', f'/v1/apps/{aid}/appInfos').get('data', [])
info = next((i for i in infos if (i['attributes'].get('appStoreState') or i['attributes'].get('state') or '') in OPEN + ('PREPARE_FOR_SUBMISSION',)), infos[0] if infos else None)
if info:
    ok(api('PATCH', f"/v1/appInfos/{info['id']}", {'data': {'type': 'appInfos', 'id': info['id'], 'relationships': {
        'primaryCategory': {'data': {'type': 'appCategories', 'id': 'REFERENCE'}},
        'secondaryCategory': {'data': {'type': 'appCategories', 'id': 'EDUCATION'}}}}}), 'category: Reference / Education')
    ard = api('GET', f"/v1/appInfos/{info['id']}/ageRatingDeclaration").get('data')
    if ard:
        # كل سؤال إمّا نعم/لا وإمّا درجة؛ نجرّب «NONE» لكل سؤال لنعرف نوعه، ثم نرسل الأجوبة كلها معًا
        SKIP = {'kidsAgeBand', 'ageRatingOverride', 'ageRatingOverrideV2', 'koreaAgeRatingOverride',
                'developerAgeRatingInfoUrl', 'gracRatingClassificationNumber'}
        want = {}
        for k, v in ard['attributes'].items():
            if k in SKIP:
                continue
            if isinstance(v, bool):
                want[k] = False
                continue
            rr = api('PATCH', f"/v1/ageRatingDeclarations/{ard['id']}", {'data': {'type': 'ageRatingDeclarations', 'id': ard['id'], 'attributes': {k: 'NONE'}}})
            want[k] = False if 'ATTRIBUTE.TYPE' in rr.get('msg', '') else 'NONE'
        print('age rating answers:', want)
        ok(api('PATCH', f"/v1/ageRatingDeclarations/{ard['id']}", {'data': {'type': 'ageRatingDeclarations', 'id': ard['id'], 'attributes': want}}), 'age rating 4+')
    ilocs = {l['attributes']['locale']: l for l in api('GET', f"/v1/appInfos/{info['id']}/appInfoLocalizations").get('data', [])}
    for lang, loc in LOC.items():
        v = L[lang]
        ia = {'name': v['name'], 'subtitle': v['sub'], 'privacyPolicyUrl': SITE + 'privacy.html'}
        il = ilocs.get(loc)
        if il:
            ok(api('PATCH', f"/v1/appInfoLocalizations/{il['id']}", {'data': {'type': 'appInfoLocalizations', 'id': il['id'], 'attributes': ia}}), 'name ' + loc)
        else:
            ok(api('POST', '/v1/appInfoLocalizations', {'data': {'type': 'appInfoLocalizations', 'attributes': dict(ia, locale=loc),
               'relationships': {'appInfo': {'data': {'type': 'appInfos', 'id': info['id']}}}}}), 'name ' + loc)

# النسخة المفتوحة: رقمها، وحقوقها، ونصوصها وصورها لكل لغة
ver = next((v for v in vs if (v['attributes'].get('appStoreState') or '') in OPEN), None)
if ver is None:
    print('FAILED: no version open for changes')
    sys.exit(1)
vid = ver['id']
ok(api('PATCH', f'/v1/appStoreVersions/{vid}', {'data': {'type': 'appStoreVersions', 'id': vid, 'attributes': {
    'versionString': VERSION, 'copyright': '2026 أبو عبد الرحمن الأثري', 'releaseType': 'AFTER_APPROVAL'}}}), 'version %s, copyright' % VERSION)

locs = {l['attributes']['locale']: l for l in api('GET', f'/v1/appStoreVersions/{vid}/appStoreVersionLocalizations').get('data', [])}
for lang, loc in LOC.items():
    v = L[lang]
    print('================', lang, loc, flush=True)
    attrs = {'description': v['desc'], 'keywords': v['kw'], 'promotionalText': v['promo'],
             'supportUrl': 'https://t.me/alhsaar4', 'marketingUrl': SITE}
    l = locs.get(loc)
    if l is None:
        r = api('POST', '/v1/appStoreVersionLocalizations', {'data': {'type': 'appStoreVersionLocalizations', 'attributes': dict(attrs, locale=loc),
                'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
        if not ok(r, 'new language ' + loc):
            continue
        l = r['data']
    else:
        ok(api('PATCH', f"/v1/appStoreVersionLocalizations/{l['id']}", {'data': {'type': 'appStoreVersionLocalizations', 'id': l['id'], 'attributes': attrs}}), 'texts ' + loc)

    files = sorted(glob.glob(f'{M}/{lang}/apple/*.png'))[:10]
    if files:
        sets = api('GET', f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets").get('data', [])
        st = next((x for x in sets if x['attributes']['screenshotDisplayType'] == 'APP_IPHONE_67'), None)
        if st is None:
            st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': 'APP_IPHONE_67'},
                     'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': l['id']}}}}}).get('data')
        else:
            for sh in api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', []):
                api('DELETE', f"/v1/appScreenshots/{sh['id']}")
        if st:
            n = sum(put_file('appScreenshots', 'appScreenshotSet', 'appScreenshotSets', st['id'], f) for f in files)
            print(f'done: {n} of {len(files)} pictures {loc}', flush=True)
    film = f'{M}/{lang}/video/preview-886x1920.mp4'
    if os.path.exists(film):
        sets = api('GET', f"/v1/appStoreVersionLocalizations/{l['id']}/appPreviewSets").get('data', [])
        ps = next((x for x in sets if x['attributes']['previewType'] == 'IPHONE_67'), None)
        if ps is None:
            ps = api('POST', '/v1/appPreviewSets', {'data': {'type': 'appPreviewSets', 'attributes': {'previewType': 'IPHONE_67'},
                     'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': l['id']}}}}}).get('data')
        else:
            for pv in api('GET', f"/v1/appPreviewSets/{ps['id']}/appPreviews").get('data', []):
                api('DELETE', f"/v1/appPreviews/{pv['id']}")
        if ps:
            print(('done: ' if put_file('appPreviews', 'appPreviewSet', 'appPreviewSets', ps['id'], film, {'previewFrameTimeCode': '00:00:08:00'}) else 'FAILED: ') + 'film ' + loc, flush=True)

# النسخة المبنية
good = [b for b in builds if b['attributes']['processingState'] == 'VALID' and not b['attributes'].get('expired')]
build_ok = bool(good) and ok(api('PATCH', f'/v1/appStoreVersions/{vid}/relationships/build', {'data': {'type': 'builds', 'id': good[0]['id']}}),
                             'build %s (%s) attached' % (VERSION, good[0]['attributes']['version'] if good else ''))
if not good:
    print('FAILED: no ready build of version', VERSION)

# بيانات المراجِع: من تطبيقاته الأخرى على الحساب نفسه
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
notes = ('Masjid Translate shows a live translation of a lecture or Friday sermon while the speaker talks. '
         'To test: open the app, keep English → Arabic (or tap the languages to change them), press «Start translating» '
         'and play any English talk near the phone (e.g. a YouTube lecture). Sentences appear translated one by one; '
         'press «Finish & save» to see the lecture in History with the translation, the original and the recording. '
         'No account or login is needed. Two engines: «Standard» is free forever (iOS Speech framework + on-device '
         'translation by Google ML Kit). «Pro» (Deepgram speech recognition + Gemini translation through our server) '
         'gives every user 60 free minutes with no sign-up; after that it needs the auto-renewable monthly subscription '
         '«masjid_pro_monthly» (with a 7-day free trial for new subscribers). The subscription page shows the price, '
         'terms of use and privacy policy links, and a Restore Purchases button. Audio is processed in real time and not stored.')
attrs = dict({k: v for k, v in contact.items() if v}, demoAccountRequired=False, notes=notes)
rdv = api('GET', f'/v1/appStoreVersions/{vid}/appStoreReviewDetail').get('data')
if rdv:
    ok(api('PATCH', f"/v1/appStoreReviewDetails/{rdv['id']}", {'data': {'type': 'appStoreReviewDetails', 'id': rdv['id'], 'attributes': attrs}}), 'review contact and notes')
else:
    ok(api('POST', '/v1/appStoreReviewDetails', {'data': {'type': 'appStoreReviewDetails', 'attributes': attrs,
       'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}}), 'review contact and notes')

if DO != 'submit':
    sys.exit(0)
print('================ submit')
if not build_ok:
    print('FAILED: not sent, the build is not attached')
    sys.exit(1)
rs = api('GET', f'/v1/apps/{aid}/reviewSubmissions?filter[state]=READY_FOR_REVIEW,UNRESOLVED_ISSUES&limit=5').get('data', [])
sub = rs[0] if rs else api('POST', '/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'},
                           'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}}).get('data')
if not sub:
    print('FAILED: the review request could not be opened')
    sys.exit(1)
# أول اشتراك يُرسل مع النسخة نفسها
for g in api('GET', f'/v1/apps/{aid}/subscriptionGroups?limit=10').get('data', []):
    for sb in api('GET', f"/v1/subscriptionGroups/{g['id']}/subscriptions?limit=20").get('data', []):
        st = sb['attributes'].get('state')
        print('subscription', sb['attributes'].get('productId'), st)
        if st in ('READY_TO_SUBMIT', 'DEVELOPER_ACTION_NEEDED', 'REJECTED'):
            ok(api('POST', '/v1/subscriptionSubmissions', {'data': {'type': 'subscriptionSubmissions', 'relationships': {
                'subscription': {'data': {'type': 'subscriptions', 'id': sb['id']}}}}}), 'subscription sent with the version')
if not api('GET', f"/v1/reviewSubmissions/{sub['id']}/items").get('data'):
    if not ok(api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
            'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': sub['id']}},
            'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}}), 'version added to the review request'):
        sys.exit(1)
r = api('PATCH', f"/v1/reviewSubmissions/{sub['id']}", {'data': {'type': 'reviewSubmissions', 'id': sub['id'], 'attributes': {'submitted': True}}})
print('SENT TO APPLE REVIEW:', r['data']['attributes'].get('state') if 'data' in r else 'FAILED')
