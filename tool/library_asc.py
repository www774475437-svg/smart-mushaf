"""An app of this account on App Store Connect: registers the app identifier, says whether the app record
exists (Apple only lets a person create it on the site), and adds the account's users as TestFlight testers."""
import json, os, time, urllib.request, urllib.error
import jwt

e = os.environ
BID = e.get('BUNDLE_ID', 'com.abualathari.quranChroma')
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
        msg = x.read().decode()[:600]
        print('HTTP', x.code, method, path.split('?')[0], msg)
        return {'error': x.code, 'msg': msg}


def out(k, v):
    if e.get('GITHUB_OUTPUT'):
        open(e['GITHUB_OUTPUT'], 'a').write(f'{k}={v}\n')


apps = api('GET', f'/v1/apps?filter[bundleId]={BID}').get('data', [])
apps = [a for a in apps if a['attributes'].get('bundleId') == BID]

if e.get('TESTERS') != '1':
    ids = [b for b in api('GET', f'/v1/bundleIds?filter[identifier]={BID}').get('data', []) if b['attributes']['identifier'] == BID]
    if ids:
        print('identifier already registered')
        bid_res = ids[0]['id']
    else:
        r = api('POST', '/v1/bundleIds', {'data': {'type': 'bundleIds', 'attributes': {'identifier': BID, 'name': e.get('BUNDLE_NAME', 'App'), 'platform': 'IOS'}}})
        print('identifier registered' if 'data' in r else 'identifier NOT registered')
        bid_res = r.get('data', {}).get('id')
    # Sign in with Apple on the identifier, for the apps that ask for it
    if bid_res and e.get('APPLE_SIGNIN') == '1':
        caps = api('GET', f'/v1/bundleIds/{bid_res}/bundleIdCapabilities').get('data', [])
        if any(c['attributes'].get('capabilityType') == 'APPLE_ID_AUTH' for c in caps):
            print('Sign in with Apple already enabled')
        else:
            r = api('POST', '/v1/bundleIdCapabilities', {'data': {'type': 'bundleIdCapabilities', 'attributes': {'capabilityType': 'APPLE_ID_AUTH', 'settings': [{'key': 'APPLE_ID_AUTH_APP_CONSENT', 'options': [{'key': 'PRIMARY_APP_CONSENT'}]}]},
                    'relationships': {'bundleId': {'data': {'type': 'bundleIds', 'id': bid_res}}}}})
            print('Sign in with Apple enabled' if 'data' in r else 'Sign in with Apple NOT enabled')
    # notices (push) on the identifier, for the apps that ask for it
    if bid_res and e.get('APPLE_ATTEST') == '1':
        caps = api('GET', f'/v1/bundleIds/{bid_res}/bundleIdCapabilities').get('data', [])
        if not any(c['attributes'].get('capabilityType') == 'APP_ATTEST' for c in caps):
            r = api('POST', '/v1/bundleIdCapabilities', {'data': {'type': 'bundleIdCapabilities', 'attributes': {'capabilityType': 'APP_ATTEST'},
                    'relationships': {'bundleId': {'data': {'type': 'bundleIds', 'id': bid_res}}}}})
            print('App Attest capability:', 'on' if 'data' in r else r)
    if bid_res and e.get('APPLE_PUSH') == '1':
        caps = api('GET', f'/v1/bundleIds/{bid_res}/bundleIdCapabilities').get('data', [])
        if any(c['attributes'].get('capabilityType') == 'PUSH_NOTIFICATIONS' for c in caps):
            print('Push already enabled')
        else:
            r = api('POST', '/v1/bundleIdCapabilities', {'data': {'type': 'bundleIdCapabilities', 'attributes': {'capabilityType': 'PUSH_NOTIFICATIONS'},
                    'relationships': {'bundleId': {'data': {'type': 'bundleIds', 'id': bid_res}}}}})
            print('Push enabled' if 'data' in r else 'Push NOT enabled')
    if apps:
        print('app record:', apps[0]['attributes']['name'])
        out('ready', 1)
    else:
        print('::warning::The app record is not in App Store Connect yet (My Apps > + > New App, bundle ID ' + BID + '); built only, nothing uploaded.')
        out('ready', 0)
    raise SystemExit(0)

aid = apps[0]['id']
groups = api('GET', f'/v1/apps/{aid}/betaGroups').get('data', [])
g = next((x for x in groups if x['attributes'].get('isInternalGroup')), None)
if not g:
    g = api('POST', '/v1/betaGroups', {'data': {'type': 'betaGroups', 'attributes': {'name': 'Team', 'isInternalGroup': True, 'hasAccessToAllBuilds': True},
                                                 'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}}).get('data')
print('group', bool(g))
for u in api('GET', '/v1/users?limit=50').get('data', []):
    a = u['attributes']
    r = api('POST', '/v1/betaTesters', {'data': {'type': 'betaTesters',
            'attributes': {'email': a['username'], 'firstName': a.get('firstName') or 'Tester', 'lastName': a.get('lastName') or 'One'},
            'relationships': {'betaGroups': {'data': [{'type': 'betaGroups', 'id': g['id']}]}}}})
    print('tester added' if 'data' in r else 'tester not added (may already be one)')
