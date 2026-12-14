"""«دفتر الحسابات الذكي» on Google Play: the store page (texts, icon, pictures), the bundle on a track, and the
subscriptions and support products. Signs in keyless with the workflow's Google credentials (play-upload)."""
import os, sys, glob
import google.auth
from google.auth.transport.requests import AuthorizedSession

PKG = 'com.abualathari.smart_ledger'
D = 'tool/store/ledger/play/'
cred, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/androidpublisher'])
s = AuthorizedSession(cred)
A = f'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}'
U = f'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}'


def ok(r, what, fatal=True):
    if r.status_code >= 300:
        print('FAILED', what, r.status_code, r.url.split('?')[0][-90:], r.text[:1500] if 'html' not in r.text[:30].lower() else '')
        if fatal:
            sys.exit(1)
        return None
    print('done:', what)
    return r.json() if r.text else {}


def rd(n):
    return open(D + n, encoding='utf-8').read().strip()


def money(usd, cur='USD'):
    return {'currencyCode': cur, 'units': str(int(usd)), 'nanos': int(round((usd % 1) * 1e9))}


ONLY = os.environ.get('ONLY', '')
if ONLY != 'products':
  edit = ok(s.post(f'{A}/edits'), 'open edit')['id']
  E = f'{A}/edits/{edit}'
  # the store page in every language: texts, and the pictures made in smart-ledger (store-media branch)
  if os.environ.get('LISTING', 'yes') != 'no':
      sys.path.insert(0, 'tool/store/ledger')
      from listing import L
      SM = os.environ.get('STORE_MEDIA', '/tmp/sm')
      for code, lang, title, short, full in L:
          ok(s.put(f'{E}/listings/{code}', json={'language': code, 'title': title, 'shortDescription': short, 'fullDescription': full}), 'listing ' + code)
          shots = sorted(glob.glob(f'{SM}/{lang}/play/*.png'))[:8] or (sorted(glob.glob(D + '[0-9]-*.png')) if lang == 'ar' else [])
          feat = f'{SM}/{lang}/feature.png' if os.path.exists(f'{SM}/{lang}/feature.png') else D + 'feature.png'
          for kind, files in (('icon', [D + 'icon512.png']), ('featureGraphic', [feat]), ('phoneScreenshots', shots)):
              if not files:
                  continue
              s.delete(f'{E}/listings/{code}/{kind}')
              for f in files:
                  ok(s.post(f'{U}/edits/{edit}/listings/{code}/{kind}?uploadType=media', data=open(f, 'rb').read(), headers={'Content-Type': 'image/png'}), f'{code} {kind} {os.path.basename(f)}', False)

  aab = os.environ.get('AAB')
  if aab and os.path.exists(aab):
      size = os.path.getsize(aab)
      st = s.post(f'{U}/edits/{edit}/bundles?uploadType=resumable', headers={'X-Upload-Content-Type': 'application/octet-stream', 'X-Upload-Content-Length': str(size)})
      if st.status_code >= 300:
          print('FAILED start upload', st.status_code, st.text[:1500])
          sys.exit(1)
      with open(aab, 'rb') as f:
          r = s.put(st.headers['Location'], data=f, headers={'Content-Type': 'application/octet-stream', 'Content-Length': str(size)}, timeout=3600)
      vc = ok(r, 'upload bundle')['versionCode']
      track = os.environ.get('TRACK', 'internal')
      for status in (os.environ.get('STATUS', 'completed'), 'draft'):
          r = s.put(f'{E}/tracks/{track}', json={'track': track, 'releases': [{'versionCodes': [str(vc)], 'status': status,
                    'releaseNotes': [{'language': 'ar', 'text': 'ويدجت للشاشة الرئيسية، و«سامح في الباقي» مع سجل المسامحات، وشريط السداد لكل دين، وإيصال صورة، وتقويم المواعيد، وترتيب الزبائن، وسجل الدفتر كله، والميزانية الشهرية، والصرف المتكرر، والرصيد بعد كل حركة، ومقارنة بالشهر الماضي، وجداول إكسل، وشكل جديد على نسق الآيفون.'}]}]})
          if ok(r, f'release {vc} on {track} as {status}', False) is not None:
              break
  r = s.post(f'{E}:commit')
  if r.status_code >= 300 and 'changesNotSentForReview' in r.text:
      r = s.post(f'{E}:commit?changesNotSentForReview=true')
  ok(r, 'commit', False)

# ---------- products (Google lets these exist only after a bundle with the billing permission is uploaded)


def regional(usd):
    r = ok(s.post(f'{A}/pricing:convertRegionPrices', json={'price': money(usd)}), f'prices for ${usd}', False) or {}
    return r.get('convertedRegionPrices', {}), (r.get('regionVersion') or {}).get('version')


for pid, period, usd, title in (('ledger.plus.monthly', 'P1M', 1.99, 'الاشتراك الشهري'), ('ledger.plus.yearly', 'P1Y', 11.99, 'الاشتراك السنوي')):
    if s.get(f'{A}/subscriptions/{pid}').status_code == 200:
        print('subscription already there:', pid)
        continue
    conv, ver = regional(usd)
    cfgs = [{'regionCode': k, 'newSubscriberAvailability': True, 'price': v['price']} for k, v in conv.items()]
    bp = 'monthly' if period == 'P1M' else 'yearly'
    body = {'packageName': PKG, 'productId': pid,
            'listings': [{'languageCode': 'ar', 'title': title, 'benefits': ['قيود بلا حدّ', 'أشخاص بلا حدّ', 'كشوف وتقارير بلا حدّ'],
                          'description': 'قيود وأشخاص بلا حدّ في دفترك'}],
            'basePlans': [{'basePlanId': bp,
                           'autoRenewingBasePlanType': {'billingPeriodDuration': period, 'gracePeriodDuration': 'P3D', 'resubscribeState': 'RESUBSCRIBE_STATE_ACTIVE'},
                           'regionalConfigs': cfgs,
                           'otherRegionsConfig': {'usdPrice': money(usd), 'eurPrice': money(usd, 'EUR'), 'newSubscriberAvailability': True}}]}
    r = ok(s.post(f'{A}/subscriptions?productId={pid}&regionsVersion.version={ver}', json=body), 'subscription ' + pid, False)
    if r is not None:
        ok(s.post(f'{A}/subscriptions/{pid}/basePlans/{bp}:activate', json={}), 'base plan active ' + pid, False)

for pid, usd in (('ledger.tip.1', 0.99), ('ledger.tip.3', 2.99), ('ledger.tip.5', 4.99), ('ledger.tip.10', 9.99)):
    if s.get(f'{A}/onetimeproducts/{pid}').status_code == 200:
        print('one-time product already there:', pid)
        continue
    conv, ver = regional(usd)
    cfgs = [{'regionCode': k, 'availability': 'AVAILABLE', 'price': v['price']} for k, v in conv.items()]
    body = {'packageName': PKG, 'productId': pid,
            'listings': [{'languageCode': 'ar', 'title': 'دعم الدفتر', 'description': 'دعم مرة واحدة لتطوير دفتر الحسابات'}],
            'purchaseOptions': [{'purchaseOptionId': 'buy', 'buyOption': {'legacyCompatible': True, 'multiQuantityEnabled': False},
                                 'regionalPricingAndAvailabilityConfigs': cfgs,
                                 'newRegionsConfig': {'usdPrice': money(usd), 'eurPrice': money(usd, 'EUR'), 'availability': 'AVAILABLE'}}]}
    r = ok(s.patch(f'{A}/onetimeproducts/{pid}?allowMissing=true&regionsVersion.version={ver}&updateMask=listings,purchaseOptions', json=body), 'support ' + pid, False)
    if r is not None:
        act = lambda base: s.post(f'{A}/{base}/{pid}/purchaseOptions:batchUpdateStates', json={'requests': [{'activatePurchaseOptionRequest':
           {'packageName': PKG, 'productId': pid, 'purchaseOptionId': 'buy'}}]})
        r2 = act('oneTimeProducts')
        if r2.status_code == 404:
            r2 = act('onetimeproducts')
        ok(r2, 'support active ' + pid, False)
print('ALL DONE')
