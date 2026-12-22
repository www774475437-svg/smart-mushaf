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
        print('HTTP', x.code, method, path.split('?')[0], ' '.join(x.read().decode().split())[:3000])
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
• حساب اختياري بحساب Apple أو Google، وصفحة شخصية لمقاطعك ومنشوراتك.
• صفحة «المقاطع»: تصفّح ما ينشره الناس، واستعمل قالب أي مقطع يعجبك.

لا إعلانات ولا تتبّع. التطبيق مجاني."""
KEYS = 'قرآن,فيديو,ريلز,كروما,تلاوة,آيات,تصميم,مقاطع,قرآنية,مصحف,حالات,quran,video,reels'
NEWS = """• مظهر جديد للتطبيق كله: أزرار بلورية، ومفاتيح ومنزلقات وأشرطة اختيار بشكل واحد في كل الصفحات، فاتحاً وليلياً.
• الصفحات تفتح في مكانها، والرجوع بالسحب من حافة الشاشة.
• «مشاهدة» من صفحة القارئ: السورة كاملة على خلفية حقيقية، وتحفظها فيديو أو تعدّلها.
• اسم السورة واسم القارئ في الفيديو، وخلفيات جاهزة من صور ومقاطع.
• القالب يغيّر التصميم كله، وزر «أضف قالبي الحالي».
• الشاشة تبقى مضاءة وأنت تشاهد، وتذكيرات على الجوال تفتح مكانها في التطبيق.
• توقيت كل كلمة للقرآن كاملاً بأصوات قرّاء جدد، منهم: صلاح البدير، محمد المحيسني، محمد جبريل، الطبلاوي، عادل الكلباني، ياسر القرشي، هاني الرفاعي، عبد الله خياط.
• صوت المقدمة يتبع قارئ كل صفحة.
• إصلاح شريط التنقل على الآيباد، وإصلاحات وتحسينات كثيرة."""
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
busy = [v for v in vers if v['attributes'].get('appStoreState') in ('WAITING_FOR_REVIEW', 'IN_REVIEW', 'PENDING_DEVELOPER_RELEASE', 'PROCESSING_FOR_APP_STORE')]
live = any(v['attributes'].get('appStoreState') == 'READY_FOR_SALE' for v in vers)
# SUBMIT=2: سحب الإرسال الذي ينتظر المراجعة (لم تبدأ مراجعته) ثم تعديل النصوص وإعادة الإرسال
# SUBMIT=3: سحبه وتعديل النصوص فقط، بلا إعادة إرسال
if busy and e.get('SUBMIT') in ('2', '3') and all(v['attributes'].get('appStoreState') == 'WAITING_FOR_REVIEW' for v in busy):
    for st in ('WAITING_FOR_REVIEW', 'READY_FOR_REVIEW'):
        for x in api('GET', f'/v1/apps/{aid}/reviewSubmissions?filter[platform]=IOS&filter[state]={st}').get('data', []):
            r = api('PATCH', f"/v1/reviewSubmissions/{x['id']}", {'data': {'type': 'reviewSubmissions', 'id': x['id'], 'attributes': {'canceled': True}}})
            print('submission canceled', st, 'ok' if 'data' in r else 'FAILED')
    for _ in range(24):
        time.sleep(10)
        vers = api('GET', f'/v1/apps/{aid}/appStoreVersions?filter[platform]=IOS').get('data', [])
        states = [(v['attributes']['versionString'], v['attributes'].get('appStoreState')) for v in vers]
        if not any(s_ in ('WAITING_FOR_REVIEW', 'IN_REVIEW') for _v, s_ in states): break
    print('after cancel', states)
    edit = [v for v in vers if v['attributes'].get('appStoreState') in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED')]
    busy = [v for v in vers if v['attributes'].get('appStoreState') in ('WAITING_FOR_REVIEW', 'IN_REVIEW', 'PENDING_DEVELOPER_RELEASE', 'PROCESSING_FOR_APP_STORE')]
    e['SUBMIT'] = '1' if e.get('SUBMIT') == '2' else '0'
if busy:
    print('A version is already with Apple:', [(v['attributes']['versionString'], v['attributes'].get('appStoreState')) for v in busy], '— nothing changed')
    raise SystemExit(0)
# أحدث نسخة مقبولة: رقم الإصدار في المتجر يجب أن يطابق رقمها (1.0.N)
# نسخ الآيفون والآيباد فقط (نسخة الماك تُرفع تحت التطبيق نفسه برقم 5xx، فلا تُحسب هنا)
bl = api('GET', f'/v1/builds?filter[app]={aid}&filter[preReleaseVersion.platform]=IOS&sort=-uploadedDate&limit=8&include=preReleaseVersion')
trains = {i['id']: i['attributes'].get('version') for i in bl.get('included', []) if i['type'] == 'preReleaseVersions'}
valid = [b for b in bl.get('data', []) if b['attributes'].get('processingState') == 'VALID' and not b['attributes'].get('expired')]
print('builds', [(trains.get(((b.get('relationships', {}).get('preReleaseVersion') or {}).get('data') or {}).get('id')), b['attributes']['version'], b['attributes'].get('processingState')) for b in bl.get('data', [])])
best = valid[0] if valid else None
want = trains.get((((best or {}).get('relationships', {}).get('preReleaseVersion') or {}).get('data') or {}).get('id')) if best else None
if e.get('MIN_BUILD') and best and int(best['attributes']['version']) < int(e['MIN_BUILD']):
    print('newest valid build', best['attributes']['version'], 'is older than', e['MIN_BUILD'], '— stopping'); raise SystemExit(1)
target = want if live and want else '1.0'
if not edit:
    r = api('POST', '/v1/appStoreVersions', {'data': {'type': 'appStoreVersions', 'attributes': {'platform': 'IOS', 'versionString': target},
            'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}})
    if 'data' not in r:
        print('new version NOT opened'); raise SystemExit(1)
    print('new version opened', target)
    edit = [r['data']]
ver = edit[0]
attrs = {'copyright': '2026 Quran Chroma', 'releaseType': 'AFTER_APPROVAL'}
if live and ver['attributes']['versionString'] != target:
    attrs['versionString'] = target
r = api('PATCH', f"/v1/appStoreVersions/{ver['id']}", {'data': {'type': 'appStoreVersions', 'id': ver['id'], 'attributes': attrs}})
print('version', target, 'ok' if 'data' in r else 'NOT set')

SETS = [('APP_IPHONE_67', sorted(glob.glob('chroma/docs/store/shot*.jpg'))),
        ('APP_IPAD_PRO_3GEN_129', sorted(glob.glob('chroma/docs/store/ipad*.jpg'))),   # أبل تطلب صور الآيباد 13 بوصة لأن التطبيق يعمل عليه
        # صور تطبيق الساعة (416×496، ساعة 46مم): تطلبها أبل ما دام البناء يحمل تطبيق الساعة (ios/Watch/ON في quran-chroma)
        ('APP_WATCH_SERIES_10', sorted(glob.glob('chroma/docs/store/watch*.png')))]
for loc in api('GET', f"/v1/appStoreVersions/{ver['id']}/appStoreVersionLocalizations?limit=200").get('data', []):
    lid = loc['id']
    if loc['attributes']['locale'] != 'ar-SA':   # بقية اللغات يملؤها chroma-world.yml (نصوص وصور بلغتها)، فلا تُكتب فوقها العربية
        print('kept as it is:', loc['attributes']['locale']); continue
    attrs = {'description': DESC, 'keywords': KEYS, 'supportUrl': SITE, 'marketingUrl': SITE, 'promotionalText': PROMO}
    if live:
        attrs['whatsNew'] = NEWS
    r = api('PATCH', f'/v1/appStoreVersionLocalizations/{lid}', {'data': {'type': 'appStoreVersionLocalizations', 'id': lid, 'attributes': attrs}})
    print('texts', loc['attributes']['locale'], 'ok' if 'data' in r else 'NOT set')
    sets = api('GET', f'/v1/appStoreVersionLocalizations/{lid}/appScreenshotSets').get('data', [])
    for kind, shots in SETS:
        if not shots:
            continue
        st = next((s for s in sets if s['attributes']['screenshotDisplayType'] == kind), None)
        if not st:
            st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': kind},
                     'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': lid}}}}}).get('data')
        if not st:
            print('screenshot set NOT made', kind); continue
        have = api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', [])
        if have and e.get('SHOTS') != '1':
            print('screenshots kept as they are:', kind, len(have)); continue   # صور الإصدار السابق تبقى؛ لا تُرفع من جديد إلا بطلب
        for old in have:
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
            print('screenshot', kind, os.path.basename(f), 'ok' if 'data' in r else 'NOT committed')
        time.sleep(25)
        for sc in api('GET', f"/v1/appScreenshotSets/{st['id']}/appScreenshots").get('data', []):
            print(' state', sc['attributes']['fileName'], (sc['attributes'].get('assetDeliveryState') or {}).get('state'))

rd = api('GET', f"/v1/appStoreVersions/{ver['id']}/appStoreReviewDetail").get('data')
print('review contact', 'present' if rd and rd['attributes'].get('contactPhone') else 'MISSING')
if e.get('SUBMIT') == '1':
    if not best:
        print('NO VALID BUILD — not submitted'); raise SystemExit(1)
    b = best
    r = api('PATCH', f"/v1/appStoreVersions/{ver['id']}/relationships/build", {'data': {'type': 'builds', 'id': b['id']}})
    print('build attached', want, b['attributes']['version'], 'ok' if 'error' not in r else 'FAILED')
    if 'error' in r:
        raise SystemExit(1)
    api('PATCH', f"/v1/builds/{b['id']}", {'data': {'type': 'builds', 'id': b['id'], 'attributes': {'usesNonExemptEncryption': False}}})
    # طلب مراجعة مفتوح لم يُرسل يُستعمل كما هو، وإلا يُفتح واحد
    opened = [x for x in api('GET', f'/v1/apps/{aid}/reviewSubmissions?filter[platform]=IOS&filter[state]=READY_FOR_REVIEW').get('data', [])]
    if opened:
        sid = opened[0]['id']; print('open submission reused')
    else:
        sub = api('POST', '/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'},
                  'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}})
        sid = sub.get('data', {}).get('id')
    if not sid:
        print('submission NOT opened'); raise SystemExit(1)
    items = api('GET', f'/v1/reviewSubmissions/{sid}/items').get('data', [])
    if not items:
        it = api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems',
                 'relationships': {'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': sid}},
                                   'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': ver['id']}}}}})
        print('item', 'ok' if 'data' in it else 'FAILED')
        if 'data' not in it:
            raise SystemExit(1)
    done = api('PATCH', f'/v1/reviewSubmissions/{sid}', {'data': {'type': 'reviewSubmissions', 'id': sid, 'attributes': {'submitted': True}}})
    print('SUBMITTED FOR REVIEW' if 'data' in done else 'submit FAILED')
    if 'data' not in done:
        raise SystemExit(1)
