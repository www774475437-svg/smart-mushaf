"""Turns on «Push Notifications» for the iPhone app's identifier, once (asked 2027-01-02: the alert on the phone's
screen while the app is closed). Exit 0 only when the identifier has it, so the build adds the right to the app
only when the signing profile can carry it."""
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
        print('HTTP', x.code, method, path.split('?')[0], x.read().decode()[:400])
        return {}


ok = False
for b in api('GET', f'/v1/bundleIds?filter[identifier]={BID}&limit=200').get('data', []):
    if b['attributes']['identifier'] != BID or b['attributes'].get('platform') not in ('IOS', 'UNIVERSAL'):
        continue
    caps = api('GET', f"/v1/bundleIds/{b['id']}/bundleIdCapabilities").get('data', [])
    if any(c['attributes'].get('capabilityType') == 'PUSH_NOTIFICATIONS' for c in caps):
        print('PUSH already on', b['attributes']['platform'])
        ok = True
        continue
    r = api('POST', '/v1/bundleIdCapabilities', {'data': {'type': 'bundleIdCapabilities',
            'attributes': {'capabilityType': 'PUSH_NOTIFICATIONS'},
            'relationships': {'bundleId': {'data': {'type': 'bundleIds', 'id': b['id']}}}}})
    print('PUSH enabled' if 'data' in r else 'PUSH NOT enabled', b['attributes']['platform'])
    ok = ok or 'data' in r
sys.exit(0 if ok else 1)
