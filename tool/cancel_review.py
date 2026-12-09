"""Takes one platform's version out of Apple's review (env PLAT, default MAC_OS), so the other
platforms can be sent first. The version itself stays and can be sent again later."""
import json, os, time, urllib.request
import jwt
e = os.environ
PLAT = e.get('PLAT', 'MAC_OS')
tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1100, 'aud': 'appstoreconnect-v1'},
                 e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID'], 'typ': 'JWT'})


def api(m, p, body=None):
    r = urllib.request.Request('https://api.appstoreconnect.apple.com' + p, method=m,
                               data=json.dumps(body).encode() if body else None,
                               headers={'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(r, timeout=60) as x:
            t = x.read()
            return json.loads(t) if t else {}
    except urllib.error.HTTPError as x:
        print('HTTP', x.code, m, p, x.read().decode()[:600])
        return {}


aid = api('GET', '/v1/apps?filter[bundleId]=com.abualathari.smartMushaf')['data'][0]['id']
subs = api('GET', f'/v1/reviewSubmissions?filter[app]={aid}&filter[platform]={PLAT}&limit=20').get('data', [])
for s in subs:
    print('submission', s['id'], s['attributes'].get('state'), s['attributes'].get('platform'))
done = False
for s in subs:
    if s['attributes'].get('state') in ('WAITING_FOR_REVIEW', 'IN_REVIEW', 'UNRESOLVED_ISSUES', 'READY_FOR_REVIEW'):
        r = api('PATCH', f"/v1/reviewSubmissions/{s['id']}", {'data': {'type': 'reviewSubmissions', 'id': s['id'], 'attributes': {'canceled': True}}})
        print('cancel', s['id'], (r.get('data') or {}).get('attributes', {}).get('state'))
        done = bool(r)
for v in api('GET', f'/v1/apps/{aid}/appStoreVersions?filter[platform]={PLAT}&limit=3').get('data', []):
    print('version', v['attributes']['versionString'], v['attributes'].get('appStoreState'))
print('TAKEN OUT OF REVIEW' if done else 'FAILED: nothing taken out')
