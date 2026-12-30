"""Reads what readers wrote about the app in the two stores. Answers one review on Google Play only when it is
started by hand with the review's time (as printed here) and the answer's words."""
import os, sys, json
which = sys.argv[1]
if which == 'play':
    import google.auth
    from google.auth.transport.requests import AuthorizedSession
    cred, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/androidpublisher'])
    web = AuthorizedSession(cred)
    r = web.get('https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.abualathari.smart_mushaf/reviews?maxResults=100')
    print('PLAY', r.status_code, '' if r.ok else r.text[:300])
    at, words = os.environ.get('AT', '').strip(), os.environ.get('WORDS', '').strip()
    if at and words:
        hit = [v for v in r.json().get('reviews', []) if any(c.get('userComment', {}).get('lastModified', {}).get('seconds') == at for c in v['comments'])]
        if len(hit) != 1 or any('developerComment' in c for c in hit[0]['comments']) or len(words) > 350:
            sys.exit(f'NOT SENT: found {len(hit)}, length {len(words)}, or it is answered already')
        a = web.post(f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.abualathari.smart_mushaf/reviews/{hit[0]['reviewId']}:reply", json={'replyText': words})
        print('SENT', a.status_code, a.text[:600])
        sys.exit(0 if a.ok else 1)
    for v in (r.json().get('reviews', []) if r.ok else []):
        for c in v['comments']:
            u, d = c.get('userComment'), c.get('developerComment')
            if u:
                print('REVIEW', json.dumps({'at': int(u['lastModified']['seconds']), 'stars': u.get('starRating'), 'ver': u.get('appVersionName'), 'lang': u.get('reviewerLanguage'), 'text': u.get('text', '').strip()}, ensure_ascii=False))
            if d:
                print('  ANSWERED', json.dumps(d.get('text', '')[:200], ensure_ascii=False))
else:
    import time, urllib.request
    import jwt
    e = os.environ
    tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 900, 'aud': 'appstoreconnect-v1'}, e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})
    q = urllib.request.Request('https://api.appstoreconnect.apple.com/v1/apps/6840276566/customerReviews?limit=100&sort=-createdDate', headers={'Authorization': 'Bearer ' + tok})
    d = json.loads(urllib.request.urlopen(q, timeout=60).read())
    print('APPLE', len(d.get('data', [])))
    for v in d.get('data', []):
        x = v['attributes']
        print('REVIEW', json.dumps({'at': x['createdDate'], 'stars': x['rating'], 'land': x['territory'], 'title': x['title'], 'text': x['body']}, ensure_ascii=False))
