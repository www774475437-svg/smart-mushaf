"""Prints where each platform's newest App Store version stands."""
import json, os, time, urllib.request
import jwt
e = os.environ
tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1100, 'aud': 'appstoreconnect-v1'},
                 e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID'], 'typ': 'JWT'})
def get(p):
    r = urllib.request.Request('https://api.appstoreconnect.apple.com' + p, headers={'Authorization': 'Bearer ' + tok})
    return json.loads(urllib.request.urlopen(r, timeout=60).read())
aid = get('/v1/apps?filter[bundleId]=com.abualathari.smartMushaf')['data'][0]['id']
for plat in ('IOS', 'TV_OS', 'MAC_OS'):
    for v in get(f'/v1/apps/{aid}/appStoreVersions?filter[platform]={plat}&limit=2')['data']:
        a = v['attributes']
        print('STATUS', plat, a['versionString'], a.get('appStoreState'), a.get('appVersionState'))
for b in get(f'/v1/builds?filter[app]={aid}&sort=-uploadedDate&limit=6')['data']:
    a = b['attributes']
    print('BUILD', a['version'], a.get('processingState'), a.get('expired'), a.get('uploadedDate'))
subs = get(f'/v1/reviewSubmissions?filter[app]={aid}&limit=10')['data']
for s in subs:
    print('SUB', s['id'], s['attributes'].get('platform'), s['attributes'].get('state'), s['attributes'].get('submittedDate'))
    try:
        for it in get(f"/v1/reviewSubmissions/{s['id']}/items")['data']:
            print('   ITEM', it['attributes'])
    except Exception as x:
        print('   items err', x)
try:
    for c in get('/v1/certificates?limit=50')['data']:
        a = c['attributes']
        print('CERT', c['id'], a.get('certificateType'), a.get('serialNumber'), a.get('expirationDate'), a.get('displayName'))
    for p in get('/v1/profiles?limit=50')['data']:
        a = p['attributes']
        print('PROFILE', a.get('name'), a.get('profileType'), a.get('profileState'))
except Exception as x:
    print('cert err', x)
