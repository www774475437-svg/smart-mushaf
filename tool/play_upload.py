"""Send an .aab to a Google Play track (closed testing by default) with release notes.
Signs in with the GitHub workflow's Google credentials (keyless, via the play-upload service account)."""
import os, sys
import google.auth
from google.auth.transport.requests import AuthorizedSession

PKG = os.environ.get('PKG', 'com.abualathari.smart_mushaf')
AAB = sys.argv[1]
TRACK = os.environ.get('TRACK', 'alpha')
NOTES = open('tool/play_notes.txt', encoding='utf-8').read().strip()
STATUS = os.environ.get('STATUS', 'completed')

cred, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/androidpublisher'])
s = AuthorizedSession(cred)
B = f'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}'


def ok(r, what):
    if r.status_code >= 300:
        print('FAILED', what, r.status_code, r.text[:2000])
        sys.exit(1)
    print('done:', what)
    return r.json() if r.text else {}


edit = ok(s.post(f'{B}/edits'), 'open edit')['id']
print('tracks now:', [(t['track'], [(x.get('name'), x.get('versionCodes'), x.get('status')) for x in t.get('releases', [])]) for t in ok(s.get(f'{B}/edits/{edit}/tracks'), 'read tracks').get('tracks', [])])
# resumable upload of the bundle (skipped when VC names a bundle Google already has)
vc = os.environ.get('VC')
size = os.path.getsize(AAB) if not vc else 0
start = None if vc else s.post(f'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}/edits/{edit}/bundles?uploadType=resumable',
               headers={'X-Upload-Content-Type': 'application/octet-stream', 'X-Upload-Content-Length': str(size)})
if start is not None and start.status_code >= 300:
    print('FAILED start upload', start.status_code, start.text[:2000])
    sys.exit(1)
if not vc:
    loc = start.headers['Location']
    with open(AAB, 'rb') as f:
        r = s.put(loc, data=f, headers={'Content-Type': 'application/octet-stream', 'Content-Length': str(size)}, timeout=3600)
    if r.status_code == 403 and 'already been used' in r.text:
        import re
        vc = re.search(r'Version code (\d+)', r.text).group(1)
        print('Google already has this bundle; using version code', vc)
    else:
        vc = ok(r, 'upload bundle')['versionCode']
print('versionCode', vc)
name = os.environ.get('NAME', '')
notes = [{'language': 'ar', 'text': NOTES}]
# «ما الجديد» بلغة كل صفحة لها نص مكتوب (tool/world/whatsnew.json)، فلا يقرأ أحد العربية وهو لا يعرفها
try:
    import json
    L = json.load(open('tool/world/locales.json', encoding='utf-8'))['play']
    W = json.load(open('tool/world/whatsnew.json', encoding='utf-8'))
    have = sorted(l['language'] for l in ok(s.get(f'{B}/edits/{edit}/listings'), 'read listings').get('listings', []))
    for loc in have:
        t = (W.get(L.get(loc, '')) or '').strip()
        # Google keeps 500 letters: the first lines (the newest) that fit
        while len(t) > 500 and '\n' in t:
            t = t.rsplit('\n', 1)[0]
        if loc != 'ar' and t and len(t) <= 500:
            notes.append({'language': loc, 'text': t})
    print('release notes in', len(notes), 'languages')
except Exception as x:
    print('release notes in other languages not added:', str(x)[:160])
rel = {'versionCodes': [str(vc)], 'status': STATUS, 'releaseNotes': notes}
if name:
    rel['name'] = name
# the page itself: name, short line, the store pictures and the wide picture at the head
# LISTING=1: the words and the pictures; LISTING=2: the words alone (name, short line, full description), the pictures left as they are
if os.environ.get('LISTING') in ('1', '2'):
    import glob
    title = open('tool/store/name.txt', encoding='utf-8').read().strip()
    short = open('tool/store/play_short.txt', encoding='utf-8').read().strip()
    # the Arabic page alone: the pages of the other languages have their own words and pictures (tool/world),
    # and writing the Arabic name and pictures over them would undo them
    langs = ['ar']
    full = open('tool/store/description.txt', encoding='utf-8').read().strip()
    assert len(title) <= 30 and len(short) <= 80 and len(full) <= 4000
    shots = sorted(glob.glob('art/play_[0-9]*.png'))[:8] if os.environ.get('LISTING') == '1' else []  # Google keeps 8 at most
    for lang in langs:
        ok(s.patch(f'{B}/edits/{edit}/listings/{lang}', json={'title': title, 'shortDescription': short, 'fullDescription': full}), f'title, short line and description {lang}')
        up = f'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}/edits/{edit}/listings/{lang}'
        if shots:
            ok(s.delete(f'{B}/edits/{edit}/listings/{lang}/phoneScreenshots'), f'old pictures removed {lang}')
            for f in shots:
                ok(s.post(f'{up}/phoneScreenshots?uploadType=media', data=open(f, 'rb').read(), headers={'Content-Type': 'image/png'}), f'picture {os.path.basename(f)} {lang}')
        # the tablets have a place of their own there: the same pictures taken on a tablet
        wide = sorted(glob.glob('art/ipad_[0-9][0-9].png'))[:8] if os.environ.get('LISTING') == '1' else []
        for kind in ('sevenInchScreenshots', 'tenInchScreenshots') if wide else ():
            ok(s.delete(f'{B}/edits/{edit}/listings/{lang}/{kind}'), f'old {kind} removed {lang}')
            for f in wide:
                ok(s.post(f'{up}/{kind}?uploadType=media', data=open(f, 'rb').read(), headers={'Content-Type': 'image/png'}), f'{kind} {os.path.basename(f)} {lang}')
        if os.environ.get('LISTING') == '1' and os.path.exists('art/play_banner.png'):
            s.delete(f'{B}/edits/{edit}/listings/{lang}/featureGraphic')
            ok(s.post(f'{up}/featureGraphic?uploadType=media', data=open('art/play_banner.png', 'rb').read(), headers={'Content-Type': 'image/png'}), f'wide picture {lang}')
ok(s.put(f'{B}/edits/{edit}/tracks/{TRACK}', json={'track': TRACK, 'releases': [rel]}), f'put on {TRACK} as {STATUS}')
ok(s.post(f'{B}/edits/{edit}:commit'), 'commit (sent to Google)')
