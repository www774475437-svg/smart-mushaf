"""Shows whether the App Store profiles of the app and its widgets carry the shared app group."""
import base64, plistlib, re, sys
sys.path.insert(0, 'tool')
from asc_status import get  # noqa

for p in get('/v1/profiles?limit=200&filter[profileType]=IOS_APP_STORE')['data']:
    a = p['attributes']
    if not a['name'].startswith('Tibyan'):
        continue
    raw = base64.b64decode(a['profileContent'])
    m = re.search(rb'<\?xml.*</plist>', raw, re.S)
    pl = plistlib.loads(m.group(0))
    ent = pl.get('Entitlements', {})
    print('PROFILE', a['name'], a['profileState'], 'groups=', ent.get('com.apple.security.application-groups'), 'app=', ent.get('application-identifier'))
for b in get('/v1/bundleIds?limit=200&filter[identifier]=com.abualathari.smartMushaf,com.abualathari.smartMushaf.Widgets')['data']:
    caps = get(f"/v1/bundleIds/{b['id']}/bundleIdCapabilities")['data']
    print('BUNDLE', b['attributes']['identifier'], [c['attributes']['capabilityType'] for c in caps])
