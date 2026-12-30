"""اسم التطبيق وحده في المتجرين (العربية): من tool/store/name.txt و subtitle.txt.
لا يسحب نسخة من المراجعة ولا يلمس صورة. وفي جوجل يكتب معه السطر القصير والوصف العربي من tool/store. أبل تقبل الاسم فقط إن كانت معلومات التطبيق مفتوحة للتعديل."""
import json, os, time, urllib.request, urllib.error
rd = lambda f: open('tool/store/' + f, encoding='utf-8').read().strip()
NAME, SUB = rd('name.txt'), rd('subtitle.txt')
assert len(NAME) <= 30 and len(SUB) <= 30, (len(NAME), len(SUB))


def call(m, url, tok, body=None):
    r = urllib.request.Request(url, method=m, data=json.dumps(body).encode() if body is not None else None,
                               headers={'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(r, timeout=60) as x:
            t = x.read()
            return x.status, (json.loads(t) if t else {})
    except urllib.error.HTTPError as x:
        return x.code, x.read().decode()[:500]


if os.environ.get('WHERE', 'both') in ('both', 'apple'):
    import jwt
    e = os.environ
    tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 900, 'aud': 'appstoreconnect-v1'},
                     e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID'], 'typ': 'JWT'})
    A = 'https://api.appstoreconnect.apple.com'
    aid = call('GET', A + '/v1/apps?filter[bundleId]=com.abualathari.smartMushaf', tok)[1]['data'][0]['id']
    for i in call('GET', f'{A}/v1/apps/{aid}/appInfos', tok)[1]['data']:
        st = i['attributes'].get('state') or i['attributes'].get('appStoreState')
        if st in ('READY_FOR_DISTRIBUTION', 'READY_FOR_SALE'):
            continue
        for l in call('GET', f"{A}/v1/appInfos/{i['id']}/appInfoLocalizations?limit=100", tok)[1]['data']:
            if l['attributes']['locale'].startswith('ar'):
                c, r = call('PATCH', f"{A}/v1/appInfoLocalizations/{l['id']}", tok, {'data': {'type': 'appInfoLocalizations', 'id': l['id'], 'attributes': {'name': NAME, 'subtitle': SUB}}})
                print('APPLE', st, l['attributes']['locale'], 'was', l['attributes']['name'], '->', c, r if c >= 300 else r['data']['attributes']['name'])

if os.environ.get('WHERE', 'both') in ('both', 'google'):
    import google.auth, google.auth.transport.requests as gr
    cr, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/androidpublisher'])
    cr.refresh(gr.Request())
    B = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.abualathari.smart_mushaf'
    ed = call('POST', B + '/edits', cr.token, {})[1]['id']
    print('GOOGLE was', call('GET', f'{B}/edits/{ed}/listings/ar', cr.token)[1].get('title'))
    short, full = rd('play_short.txt'), rd('description.txt')
    assert len(short) <= 80 and len(full) <= 4000
    c, r = call('PATCH', f'{B}/edits/{ed}/listings/ar', cr.token, {'title': NAME, 'shortDescription': short, 'fullDescription': full})
    print('GOOGLE title', c, r if c >= 300 else (r.get('title'), r.get('shortDescription')))
    if c < 300:
        c, r = call('POST', f'{B}/edits/{ed}:commit', cr.token)
        print('GOOGLE commit', c, r if c >= 300 else 'sent')
