"""Turns on «Sign in with Apple» for the app identifier (iPhone and Mac), once."""
import json, os, sys, time, urllib.request, urllib.error
import jwt

e = os.environ
BID = 'com.abualathari.smartMushaf'
tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 900, 'aud': 'appstoreconnect-v1'},
                 e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})


def api(method, path, body=None):
    req = urllib.request.Request('https://api.appstoreconnect.apple.com' + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'})
    try:
        r = urllib.request.urlopen(req, timeout=60).read()
        return json.loads(r) if r else {}
    except urllib.error.HTTPError as x:
        print('HTTP', x.code, method, path.split('?')[0], x.read().decode()[:500])
        return {}


bad = False
for b in api('GET', f'/v1/bundleIds?filter[identifier]={BID}&limit=200').get('data', []):
    if b['attributes']['identifier'] != BID:
        continue
    caps = api('GET', f"/v1/bundleIds/{b['id']}/bundleIdCapabilities").get('data', [])
    if any(c['attributes'].get('capabilityType') == 'APPLE_ID_AUTH' for c in caps):
        print('SIWA already on', b['attributes']['platform'])
        continue
    r = api('POST', '/v1/bundleIdCapabilities', {'data': {'type': 'bundleIdCapabilities',
            'attributes': {'capabilityType': 'APPLE_ID_AUTH', 'settings': [{'key': 'APPLE_ID_AUTH_APP_CONSENT', 'options': [{'key': 'PRIMARY_APP_CONSENT'}]}]},
            'relationships': {'bundleId': {'data': {'type': 'bundleIds', 'id': b['id']}}}}})
    print('SIWA enabled' if 'data' in r else 'SIWA NOT enabled', b['attributes']['platform'])
    bad = bad or 'data' not in r
sys.exit(1 if bad else 0)
