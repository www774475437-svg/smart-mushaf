"""Fills the App Store page of «القرآن كروما»: texts, privacy link, category and screenshots."""
import glob, hashlib, json, os, time, urllib.request, urllib.error
import jwt

e = os.environ
BID = 'com.abualathari.quranChroma'
tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1100, 'aud': 'appstoreconnect-v1'},
                 e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})


def api(method, path, body=None):
    req = urllib.request.Request('https://api.appstoreconnect.apple.com' + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'})
    try:
        r = urllib.request.urlopen(req, timeout=90).read()
        return json.loads(r) if r else {}
    except urllib.error.HTTPError as x:
        print('HTTP', x.code, method, path.split('?')[0], x.read().decode()[:500])
        return {'error': x.code}


DESC = """«القرآن كروما» يصنع لك مقاطع فيديو قرآنية جاهزة للنشر في دقائق.

اختر السورة والآيات والقارئ، فيكتب التطبيق الآيات بالرسم العثماني متزامنة مع التلاوة، ويخرج لك فيديو بالمقاس الذي تريد.

المزايا:
• عشرات القرّاء، مع بحث وتصفية ومفضلة.
• التفسير الميسر والترجمة الإنجليزية تحت الآية إن أردت.
• خلفية سوداء (كروما) للمونتاج، أو صورة أو فيديو من جهازك مع التحكم بالتكبير والموضع والتعتيم.
• كل المقاسات: طولي للريلز والحالات، عرضي لليوتيوب، مربع، ومقاس المنشور.
• جودة 720p أو 1080p، وصناعة سريعة.
• حفظ المقطع في الصور ومشاركته مباشرة.
• يعمل بلا إنترنت بعد تنزيل النص والتلاوة.
• حساب اختياري بالبريد أو بحساب Apple، وصفحة شخصية لمقاطعك ومنشوراتك.

لا إعلانات ولا تتبّع. التطبيق مجاني."""
KEYS = 'قرآن,فيديو,ريلز,كروما,تلاوة,آيات,تصميم,مقاطع,قرآنية,مصحف,حالات,quran,video,reels'
PROMO = 'اصنع مقطعاً قرآنياً للنشر في دقيقة: اختر الآيات والقارئ والمقاس.'
SITE = 'https://chromaquran.com'
PRIV = SITE + '/privacy.html'

app = [a for a in api('GET', f'/v1/apps?filter[bundleId]={BID}')['data'] if a['attributes']['bundleId'] == BID][0]
aid = app['id']
print('primary locale', app['attributes'].get('primaryLocale'))

# app-level info: privacy link, category
for info in api('GET', f'/v1/apps/{aid}/appInfos').get('data', []):
    print('appInfo state', info['attributes'].get('appStoreState') or info['attributes'].get('state'))
    r = api('PATCH', f"/v1/appInfos/{info['id']}", {'data': {'type': 'appInfos', 'id': info['id'], 'relationships': {
        'primaryCategory': {'data': {'type': 'appCategories', 'id': 'PHOTO_AND_VIDEO'}},
        'secondaryCategory': {'data': {'type': 'appCategories', 'id': 'REFERENCE'}}}}})
    print('category', 'ok' if 'data' in r else 'NOT set')
    for loc in api('GET', f"/v1/appInfos/{info['id']}/appInfoLocalizations").get('data', []):
        r = api('PATCH', f"/v1/appInfoLocalizations/{loc['id']}", {'data': {'type': 'appInfoLocalizations', 'id': loc['id'],
                'attributes': {'privacyPolicyUrl': PRIV}}})
        print('privacy link', loc['attributes']['locale'], 'ok' if 'data' in r else 'NOT set')

vers = api('GET', f'/v1/apps/{aid}/appStoreVersions?filter[platform]=IOS').get('data', [])
for v in vers:
    print('version', v['attributes']['versionString'], v['attributes'].get('appStoreState'))
edit = [v for v in vers if v['attributes'].get('appStoreState') in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED')]
if not edit:
    r = api('POST', '/v1/appStoreVersions', {'data': {'type': 'appStoreVersions', 'attributes': {'platform': 'IOS', 'versionString': '1.0'},
            'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}})
    edit = [r['data']]
ver = edit[0]
api('PATCH', f"/v1/appStoreVersions/{ver['id']}", {'data': {'type': 'appStoreVersions', 'id': ver['id'],
    'attributes': {'copyright': '2026 Quran Chroma'}}})

shots = sorted(glob.glob('chroma/docs/store/shot*.jpg'))
for loc in api('GET', f"/v1/appStoreVersions/{ver['id']}/appStoreVersionLocalizations").get('data', []):
    lid = loc['id']
    attrs = {'description': DESC, 'keywords': KEYS, 'supportUrl': SITE, 'marketingUrl': SITE, 'promotionalText': PROMO}
    r = api('PATCH', f'/v1/appStoreVersionLocalizations/{lid}', {'data': {'type': 'appStoreVersionLocalizations', 'id': lid, 'attributes': attrs}})
    print('texts', loc['attributes']['locale'], 'ok' if 'data' in r else 'NOT set')
    sets = api('GET', f'/v1/appStoreVersionLocalizations/{lid}/appScreenshotSets').get('data', [])
    st = next((s for s in sets if s['attributes']['screenshotDisplayType'] == 'APP_IPHONE_67'), None)
    if not st:
        st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': 'APP_IPHONE_67'},
                 'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': lid}}}}})['data']
    for old in api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', []):
        api('DELETE', f"/v1/appScreenshots/{old['id']}")
    for f in shots:
        b = open(f, 'rb').read()
        s = api('POST', '/v1/appScreenshots', {'data': {'type': 'appScreenshots', 'attributes': {'fileName': os.path.basename(f), 'fileSize': len(b)},
                'relationships': {'appScreenshotSet': {'data': {'type': 'appScreenshotSets', 'id': st['id']}}}}})
        if 'data' not in s:
            print('screenshot NOT created', f); continue
        for op in s['data']['attributes']['uploadOperations']:
            rq = urllib.request.Request(op['url'], method=op['method'], data=b[op['offset']:op['offset'] + op['length']],
                                        headers={h['name']: h['value'] for h in op['requestHeaders']})
            urllib.request.urlopen(rq, timeout=120).read()
        r = api('PATCH', f"/v1/appScreenshots/{s['data']['id']}", {'data': {'type': 'appScreenshots', 'id': s['data']['id'],
                'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(b).hexdigest()}}})
        print('screenshot', os.path.basename(f), 'ok' if 'data' in r else 'NOT committed')
    time.sleep(20)
    for sc in api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', []):
        print(' state', sc['attributes']['fileName'], (sc['attributes'].get('assetDeliveryState') or {}).get('state'))

# ---- الإرسال إلى مراجعة أبل للنشر للجميع (فقط حين SUBMIT=1) ----
if e.get('SUBMIT') == '1':
    builds = api('GET', f'/v1/builds?filter[app]={aid}&sort=-uploadedDate&limit=5').get('data', [])
    ok = [b for b in builds if b['attributes'].get('processingState') == 'VALID']
    print('latest builds', [(b['attributes']['version'], b['attributes'].get('processingState')) for b in builds])
    if not ok:
        print('NO VALID BUILD — not submitted')
    else:
        b = ok[0]
        r = api('PATCH', f"/v1/appStoreVersions/{ver['id']}/relationships/build", {'data': {'type': 'builds', 'id': b['id']}})
        print('build attached', b['attributes']['version'], 'ok' if 'error' not in r else 'FAILED')
        # الإعلان عن التشفير (لا يستخدم تشفيراً خاصاً)
        api('PATCH', f"/v1/builds/{b['id']}", {'data': {'type': 'builds', 'id': b['id'], 'attributes': {'usesNonExemptEncryption': False}}})
        sub = api('POST', '/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'},
                  'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}})
        if 'data' in sub:
            sid = sub['data']['id']
            it = api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems',
                     'relationships': {'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': sid}},
                                       'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': ver['id']}}}}})
            print('item', 'ok' if 'data' in it else 'FAILED')
            done = api('PATCH', f'/v1/reviewSubmissions/{sid}', {'data': {'type': 'reviewSubmissions', 'id': sid, 'attributes': {'submitted': True}}})
            print('SUBMITTED FOR REVIEW' if 'data' in done else 'submit FAILED')
