"""«ادعم التطبيق»: the amounts a reader may choose, made in the two stores (each amount an article of its own that can
be bought again and again: tibyan_support_10 is ten dollars). What is there already is left as it is.
  python3 tool/support_products.py apple          the articles at Apple, with name, price, countries and review picture
  python3 tool/support_products.py apple submit   and sends them to review
  python3 tool/support_products.py google         the articles at Google, and turns them on
Google takes them only after a bundle with the billing permission was uploaded."""
import hashlib, json, os, re, sys, time, urllib.request, urllib.error

WHERE = sys.argv[1]
SEND = len(sys.argv) > 2 and sys.argv[2] == 'submit'
SUMS = [2, 5, 10, 15, 20, 25, 30, 50, 75, 100, 150, 200, 300, 500, 700]
PID = 'tibyan_support_%d'
BID = 'com.abualathari.smartMushaf'
PKG = 'com.abualathari.smart_mushaf'
bad = 0


def say(good, what):
    global bad
    bad += not good
    print(('done: ' if good else 'FAILED: ') + what, flush=True)
    return good


if WHERE == 'apple':
    import jwt
    e = os.environ

    def tok():
        return jwt.encode({'iss': e['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1100, 'aud': 'appstoreconnect-v1'},
                          e['ASC_KEY_P8'], algorithm='ES256', headers={'kid': e['ASC_KEY_ID']})
    T = [tok(), time.time()]

    def api(method, path, body=None):
        if time.time() - T[1] > 900:
            T[0], T[1] = tok(), time.time()
        url = path if path.startswith('http') else 'https://api.appstoreconnect.apple.com' + path
        for go in range(4):
            req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body else None,
                                         headers={'Authorization': 'Bearer ' + T[0], 'Content-Type': 'application/json'})
            try:
                r = urllib.request.urlopen(req, timeout=90).read()
                return json.loads(r) if r else {}
            except urllib.error.HTTPError as x:
                msg = x.read().decode()[:700]
                if x.code in (429, 500, 502, 503) and go < 3:
                    time.sleep(8 * (go + 1))
                    continue
                if x.code != 404:
                    print('HTTP', x.code, method, url.split('?')[0].replace('https://api.appstoreconnect.apple.com', ''), msg)
                return {'error': x.code, 'msg': msg}

    def pages(path):
        out = []
        while path:
            r = api('GET', path)
            out += r.get('data', [])
            path = (r.get('links') or {}).get('next')
        return out

    apps = [a for a in pages('/v1/apps?limit=200') if a['attributes']['bundleId'].lower().replace('_', '') == BID.lower()]
    if not apps:
        print('FAILED: the app is not found')
        sys.exit(1)
    aid = apps[0]['id']
    print('app', apps[0]['attributes']['name'], apps[0]['attributes']['bundleId'])
    shot = open('tool/store/support/review.png', 'rb').read()
    lands = [t['id'] for t in pages('/v1/territories?limit=200') if t['id'] != 'CHN']
    have = {p['attributes']['productId']: p for p in pages(f'/v1/apps/{aid}/inAppPurchasesV2?limit=200')}
    note = ('Optional one-time support for the developer (a tip), used for promoting and improving the app. It unlocks nothing: every feature is free. '
            'Where: Settings (last group) > «ادعم التطبيق», or Browse > «المزيد» (More) > «ادعم التطبيق». The other amounts are behind «مبلغ آخر» (another amount).')
    for d in SUMS:
        pid = PID % d
        p = have.get(pid) or api('POST', '/v2/inAppPurchases', {'data': {'type': 'inAppPurchases', 'attributes': {
            'name': f'Support {d}', 'productId': pid, 'inAppPurchaseType': 'CONSUMABLE', 'reviewNote': note},
            'relationships': {'app': {'data': {'type': 'apps', 'id': aid}}}}}).get('data')
        if not say(bool(p), pid):
            continue
        i = p['id']
        R = {'data': {'type': 'inAppPurchases', 'id': i}}
        lo = {x['attributes']['locale'] for x in api('GET', f'/v2/inAppPurchases/{i}/inAppPurchaseLocalizations').get('data', [])}
        for loc, name, desc in (('ar-SA', f'دعم التطبيق {d}', 'دعم مرة واحدة لنشر التطبيق وتطويره'), ('en-US', f'Support the app {d}', 'One-time support to promote the app')):
            if loc not in lo:
                say('error' not in api('POST', '/v1/inAppPurchaseLocalizations', {'data': {'type': 'inAppPurchaseLocalizations',
                    'attributes': {'locale': loc, 'name': name, 'description': desc}, 'relationships': {'inAppPurchaseV2': R}}}), f'  name {loc}')
        if not api('GET', f'/v2/inAppPurchases/{i}/inAppPurchaseAvailability').get('data'):
            say('error' not in api('POST', '/v1/inAppPurchaseAvailabilities', {'data': {'type': 'inAppPurchaseAvailabilities',
                'attributes': {'availableInNewTerritories': True},
                'relationships': {'inAppPurchase': R, 'availableTerritories': {'data': [{'type': 'territories', 'id': t} for t in lands]}}}}), '  countries')
        # Apple gives an empty schedule to every new one: it is the prices in it that count
        ps = api('GET', f'/v2/inAppPurchases/{i}/iapPriceSchedule').get('data')
        if not ps or not api('GET', f"/v1/inAppPurchasePriceSchedules/{ps['id']}/manualPrices?limit=5").get('data'):
            pts = pages(f'/v2/inAppPurchases/{i}/pricePoints?filter[territory]=USA&limit=8000')
            want = [x for x in pts if abs(float(x['attributes'].get('customerPrice') or 0) - d) < 0.001] or \
                   [x for x in pts if abs(float(x['attributes'].get('customerPrice') or 0) - (d - 0.01)) < 0.001]
            if not want:
                say(False, f'  no price of ${d} among {len(pts)}')
            else:
                say('error' not in api('POST', '/v1/inAppPurchasePriceSchedules', {'data': {'type': 'inAppPurchasePriceSchedules',
                    'relationships': {'inAppPurchase': R, 'baseTerritory': {'data': {'type': 'territories', 'id': 'USA'}},
                                      'manualPrices': {'data': [{'type': 'inAppPurchasePrices', 'id': '${p}'}]}}},
                    'included': [{'type': 'inAppPurchasePrices', 'id': '${p}', 'attributes': {'startDate': None},
                                  'relationships': {'inAppPurchaseV2': R, 'inAppPurchasePricePoint': {'data': {'type': 'inAppPurchasePricePoints', 'id': want[0]['id']}}}}]}),
                    '  price $' + want[0]['attributes']['customerPrice'])
        old = api('GET', f'/v2/inAppPurchases/{i}/appStoreReviewScreenshot').get('data')
        if old and (old['attributes'].get('assetDeliveryState') or {}).get('state') == 'FAILED':
            api('DELETE', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{old['id']}")
            old = None
        if not old:
            r = api('POST', '/v1/inAppPurchaseAppStoreReviewScreenshots', {'data': {'type': 'inAppPurchaseAppStoreReviewScreenshots',
                    'attributes': {'fileName': 'review.png', 'fileSize': len(shot)}, 'relationships': {'inAppPurchaseV2': R}}}).get('data')
            good = bool(r)
            if r:
                for op in r['attributes']['uploadOperations']:
                    q = urllib.request.Request(op['url'], method=op['method'], data=shot[op['offset']:op['offset'] + op['length']],
                                               headers={h['name']: h['value'] for h in op['requestHeaders']})
                    urllib.request.urlopen(q, timeout=180).read()
                good = 'error' not in api('PATCH', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{r['id']}", {'data': {'type': 'inAppPurchaseAppStoreReviewScreenshots',
                    'id': r['id'], 'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(shot).hexdigest()}}})
            say(good, '  picture for the reviewer')
    time.sleep(20)
    for p in sorted(pages(f'/v1/apps/{aid}/inAppPurchasesV2?limit=200'), key=lambda x: x['attributes']['productId']):
        a = p['attributes']
        if not a['productId'].startswith('tibyan_support_'):
            continue
        print('STATE', a['productId'], a.get('state'))
        if SEND and a.get('state') in ('READY_TO_SUBMIT', 'DEVELOPER_ACTION_NEEDED', 'REJECTED'):
            say('error' not in api('POST', '/v1/inAppPurchaseSubmissions', {'data': {'type': 'inAppPurchaseSubmissions', 'relationships': {
                'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': p['id']}}}}}), '  sent to review')
else:
    import google.auth
    from google.auth.transport.requests import AuthorizedSession
    cred, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/androidpublisher'])
    s = AuthorizedSession(cred)
    A = f'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}'

    def ok(r, what):
        if r.status_code >= 300:
            print('FAILED', what, r.status_code, r.text[:900] if '<html' not in r.text[:60].lower() else '')
        say(r.status_code < 300, what)
        return r.json() if r.status_code < 300 and r.text else None

    def money(d, cur='USD'):
        return {'currencyCode': cur, 'units': str(d), 'nanos': 0}

    for d in SUMS:
        pid = PID % d
        was = s.get(f'{A}/onetimeproducts/{pid}')
        if was.status_code != 200:
            c = ok(s.post(f'{A}/pricing:convertRegionPrices', json={'price': money(d)}), f'${d} in every land')
            if not c:
                continue
            body = {'packageName': PKG, 'productId': pid,
                    'listings': [{'languageCode': 'ar', 'title': f'دعم التطبيق {d}', 'description': 'دعم مرة واحدة لنشر التطبيق وتطويره'},
                                 {'languageCode': 'en-US', 'title': f'Support the app {d}', 'description': 'One-time support to promote and improve the app'}],
                    'purchaseOptions': [{'purchaseOptionId': 'buy', 'buyOption': {'legacyCompatible': True, 'multiQuantityEnabled': False},
                                         'regionalPricingAndAvailabilityConfigs': [{'regionCode': k, 'availability': 'AVAILABLE', 'price': v['price']} for k, v in c.get('convertedRegionPrices', {}).items()],
                                         'newRegionsConfig': {'usdPrice': money(d), 'eurPrice': money(d, 'EUR'), 'availability': 'AVAILABLE'}}]}
            ver = (c.get('regionVersion') or {}).get('version')
            U = f'{A}/onetimeproducts/{pid}?allowMissing=true&regionsVersion.version={ver}&updateMask=listings,purchaseOptions'
            opt = body['purchaseOptions'][0]
            left = []
            r = s.patch(U, json=body)
            # some lands have a highest price of their own: an amount above it is not offered there
            while r.status_code == 400 and 'must be between' in r.text and len(left) < 60:
                land = re.search(r'Price for ([A-Z]{2}) must', r.text)
                if not land:
                    break
                left.append(land.group(1))
                opt['regionalPricingAndAvailabilityConfigs'] = [x for x in opt['regionalPricingAndAvailabilityConfigs'] if x['regionCode'] != land.group(1)]
                r = s.patch(U, json=body)
            if left:
                print('  not offered in', ' '.join(left))
            if not ok(r, pid):
                continue
        for base in ('oneTimeProducts', 'onetimeproducts'):
            r = s.post(f'{A}/{base}/{pid}/purchaseOptions:batchUpdateStates', json={'requests': [{'activatePurchaseOptionRequest':
                       {'packageName': PKG, 'productId': pid, 'purchaseOptionId': 'buy'}}]})
            if r.status_code != 404:
                break
        ok(r, pid + ' turned on')
    r = s.get(f'{A}/oneTimeProducts?pageSize=100')
    for x in (r.json().get('oneTimeProducts', []) if r.status_code == 200 else []):
        print('STATE', x['productId'], [(o.get('purchaseOptionId'), o.get('state')) for o in x.get('purchaseOptions', [])])
print('faults:', bad)
sys.exit(1 if bad else 0)
