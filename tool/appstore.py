"""The App Store page of the app through the App Store Connect API: what is there, and what is still missing."""
import json, os, time, urllib.request, urllib.error
import jwt

e = os.environ
tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1100, 'aud': 'appstoreconnect-v1'},
                 e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})


def api(method, path, body=None):
    req = urllib.request.Request('https://api.appstoreconnect.apple.com' + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'})
    try:
        r = urllib.request.urlopen(req, timeout=60).read()
        return json.loads(r) if r else {}
    except urllib.error.HTTPError as x:
        msg = x.read().decode()[:700]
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
