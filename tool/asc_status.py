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
