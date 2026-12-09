"""Waits (up to WAIT_MIN minutes) until the app info shared by all versions can be changed again,
that is when Apple has finished the version now in review. Exit 0 when it can, 1 when time runs out."""
import json, os, sys, time, urllib.request
import jwt
e = os.environ
end = time.time() + int(e.get('WAIT_MIN', '330')) * 60
while True:
    tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1100, 'aud': 'appstoreconnect-v1'},
                     e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID'], 'typ': 'JWT'})
    def get(p):
        r = urllib.request.Request('https://api.appstoreconnect.apple.com' + p, headers={'Authorization': 'Bearer ' + tok})
        return json.loads(urllib.request.urlopen(r, timeout=60).read())
    try:
        aid = get('/v1/apps?filter[bundleId]=com.abualathari.smartMushaf')['data'][0]['id']
        st = [i['attributes'].get('state') for i in get(f'/v1/apps/{aid}/appInfos')['data']]
        print(time.strftime('%H:%M'), 'app info states', st, flush=True)
        if not any(s in ('IN_REVIEW', 'WAITING_FOR_REVIEW') for s in st):
            sys.exit(0)
    except Exception as x:
        print('check failed', x, flush=True)
    if time.time() > end:
        sys.exit(1)
    time.sleep(300)
