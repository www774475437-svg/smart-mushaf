"""Read-only: prints where the uploaded builds of «القرآن كروما» stand at Apple (processing, valid, or refused and why).
Changes nothing."""
import json, os, time, urllib.request, urllib.error
import jwt

e = os.environ
BID = 'com.abualathari.quranChroma'
tok = jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 900, 'aud': 'appstoreconnect-v1'},
                 e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID'], 'typ': 'JWT'})


def get(p):
    r = urllib.request.Request('https://api.appstoreconnect.apple.com' + p, headers={'Authorization': 'Bearer ' + tok})
    try:
        return json.loads(urllib.request.urlopen(r, timeout=60).read())
    except urllib.error.HTTPError as x:
        print('HTTP', x.code, p.split('?')[0], x.read().decode()[:400])
        return {}


aid = [a for a in get(f'/v1/apps?filter[bundleId]={BID}')['data'] if a['attributes']['bundleId'] == BID][0]['id']

# صفحة المتجر: كل نسخة وحالها عند أبل، والبناء المرفق بها، وعدد صورها (قراءة فقط)
print('== store versions')
for v in get(f'/v1/apps/{aid}/appStoreVersions?limit=12').get('data', []):
    va = v['attributes']
    st = va.get('appStoreState')
    print('STORE', va.get('platform'), va.get('versionString'), st)
    if st in ('READY_FOR_SALE', 'REPLACED_WITH_NEW_VERSION'):
        continue
    b = (get(f"/v1/appStoreVersions/{v['id']}/build").get('data') or {}).get('attributes', {})
    print('   build', b.get('version'), b.get('processingState'))
    for l in get(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations").get('data', []):
        la = l['attributes']
        print('   texts', la.get('locale'), 'description=', len(la.get('description') or ''), 'whatsNew=', len(la.get('whatsNew') or ''))
        for ss in get(f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets").get('data', []):
            sh = get(f"/v1/appScreenshotSets/{ss['id']}/appScreenshots").get('data', [])
            print('   pictures', ss['attributes'].get('screenshotDisplayType'), len(sh),
                  sorted({(x['attributes'].get('assetDeliveryState') or {}).get('state') or '?' for x in sh}),
                  [x['attributes'].get('fileName') for x in sh][:3])
for sub in get(f'/v1/apps/{aid}/reviewSubmissions?limit=6').get('data', []):
    print('REVIEW', sub['attributes'].get('platform'), sub['attributes'].get('state'), sub['attributes'].get('submittedDate'))

print('== builds')
bs = get(f'/v1/builds?filter[app]={aid}&sort=-uploadedDate&limit=10&include=buildBetaDetail,preReleaseVersion')
inc = {(i['type'], i['id']): i['attributes'] for i in bs.get('included', [])}
for b in bs.get('data', []):
    a = b['attributes']
    rel = b.get('relationships', {})
    bd = inc.get(('buildBetaDetails', ((rel.get('buildBetaDetail') or {}).get('data') or {}).get('id')), {})
    pv = inc.get(('preReleaseVersions', ((rel.get('preReleaseVersion') or {}).get('data') or {}).get('id')), {})
    print('BUILD', pv.get('version'), a.get('version'), a.get('processingState'), 'expired=', a.get('expired'),
          'uploaded=', a.get('uploadedDate'), 'internal=', bd.get('internalBuildState'), 'external=', bd.get('externalBuildState'),
          'encryption=', a.get('usesNonExemptEncryption'))

print('== uploads')
ups = get(f'/v1/apps/{aid}/buildUploads?limit=10&sort=-uploadedDate')
if not ups.get('data'):
    ups = get(f'/v1/apps/{aid}/buildUploads?limit=10')
for u in ups.get('data', []):
    a = u['attributes']
    st = a.get('state') or {}
    print('UPLOAD', a.get('cfBundleShortVersionString'), a.get('cfBundleVersion'), a.get('uploadedDate') or a.get('createdDate'),
          st.get('state') if isinstance(st, dict) else st)
    if isinstance(st, dict):
        for k in ('errors', 'warnings', 'infos'):
            for m in st.get(k) or []:
                print('   ', k.upper(), m.get('code'), m.get('description') or m.get('message') or m)

print('== groups')
for g in get(f'/v1/apps/{aid}/betaGroups').get('data', []):
    a = g['attributes']
    n = get(f"/v1/betaGroups/{g['id']}/builds?limit=200").get('data', [])
    print('GROUP', a.get('name'), 'internal=', a.get('isInternalGroup'), 'allBuilds=', a.get('hasAccessToAllBuilds'),
          'builds=', sorted(int(x['attributes'].get('version') or 0) for x in n)[-8:],
          'testers=', len(get(f"/v1/betaGroups/{g['id']}/betaTesters?limit=50").get('data', [])))

print('== newest in detail')
for b in bs.get('data', [])[:4]:
    d = get(f"/v1/builds/{b['id']}/buildBetaDetail").get('data') or {}
    print('DETAIL', b['attributes'].get('version'), json.dumps(d.get('attributes'), ensure_ascii=False))
    print('   ATTR', json.dumps({k: v for k, v in b['attributes'].items() if k not in ('iconAssetToken',)}, ensure_ascii=False))
    loc = get(f"/v1/builds/{b['id']}/betaBuildLocalizations").get('data', [])
    print('   NOTES', [(x['attributes'].get('locale'), bool(x['attributes'].get('whatsNew'))) for x in loc])

print('== crashes (TestFlight)')
cs = get(f'/v1/apps/{aid}/betaFeedbackCrashSubmissions?limit=5&sort=-createdDate')
for c in cs.get('data', []):
    a = c['attributes']
    print('CRASH', a.get('createdDate'), a.get('buildBundleId'), 'build=', (a.get('appVersion') or ''), a.get('deviceModel'), a.get('osVersion'), 'comment=', a.get('comment'))
    log = get(f"/v1/betaFeedbackCrashSubmissions/{c['id']}/crashLog")
    txt = ((log.get('data') or {}).get('attributes') or {}).get('logText') or ''
    lines = txt.splitlines()
    keep = [l for l in lines if any(k in l for k in ('Exception', 'Termination', 'Triggered', 'QuranChroma', 'Thread 0', 'Crashed', 'reason'))]
    print('\n'.join(keep[:60]))
    print('-----')

print('== sizes (newest build)')
if bs.get('data'):
    b0 = bs['data'][0]
    bx = get(f"/v1/builds/{b0['id']}?include=buildBundles")
    for bb in [i for i in bx.get('included', []) if i['type'] == 'buildBundles']:
        fs = get(f"/v1/buildBundles/{bb['id']}/buildBundleFileSizes?limit=200").get('data', [])
        for f in fs:
            a = f['attributes']
            if a.get('deviceModel') in ('Universal', 'iPhone17,1', 'iPhone12,8', 'iPhone14,7', 'iPhone10,4') or 'Universal' in str(a.get('deviceModel')):
                print('SIZE', b0['attributes'].get('version'), a.get('deviceModel'), a.get('osVersion'), 'download=', round((a.get('downloadBytes') or 0)/1e6, 1), 'MB', 'install=', round((a.get('installBytes') or 0)/1e6, 1), 'MB')
        if fs:
            mx = max(fs, key=lambda f: f['attributes'].get('installBytes') or 0)['attributes']
            print('SIZE max', mx.get('deviceModel'), round((mx.get('downloadBytes') or 0)/1e6, 1), round((mx.get('installBytes') or 0)/1e6, 1))
