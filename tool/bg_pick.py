#!/usr/bin/env python3
"""Nature backgrounds for «المشاهدة», from Wikimedia Commons: only files marked CC0 or public domain.

  python3 tool/bg_pick.py find out/     candidates of every kind, on numbered sheets to choose from
  python3 tool/bg_pick.py make out/     the chosen ones (tool/bg_chosen.json): wide, a little darkened, with small copies
"""
import io, json, os, sys, time, urllib.parse, urllib.request
from PIL import Image, ImageDraw, ImageEnhance
UA = {'User-Agent': 'TibyanQuranBackgrounds/1.0 (https://github.com/www774475437-svg/smart-mushaf)'}
API = 'https://commons.wikimedia.org/w/api.php?'
KINDS = [
    ('night', 'ليل ونجوم', ['night sky stars milky way landscape', 'starry night mountains']),
    ('desert', 'صحراء', ['sand dunes desert', 'desert dunes sunset']),
    ('mountain', 'جبال', ['mountain landscape dusk', 'mountains fog valley']),
    ('sea', 'بحر', ['ocean waves sunset', 'sea horizon dusk']),
    ('sky', 'سماء وغيوم', ['clouds sky sunset', 'dramatic clouds']),
    ('forest', 'أشجار وضباب', ['forest fog trees', 'misty forest']),
    ('water', 'أنهار وشلالات', ['waterfall long exposure', 'river valley landscape']),
    ('mosque', 'مساجد', ['mosque night architecture', 'mosque dome sunset']),
]
FREE = 'haswbstatement:P275=Q6938433|P6216=Q19652'
def get(url, tries=4):
    for k in range(tries):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60).read()
        except Exception as e:
            if k == tries - 1: raise
            time.sleep(2 * (k + 1))
def search(q, n=12):
    p = dict(action='query', format='json', generator='search', gsrnamespace='6', gsrlimit=str(n),
             gsrsearch=f'{q} filetype:bitmap filew:>1900 fileh:>1000 {FREE}', prop='imageinfo',
             iiprop='url|size|mime|extmetadata', iiurlwidth='480', iiextmetadatafilter='LicenseShortName')
    j = json.loads(get(API + urllib.parse.urlencode(p)))
    out = []
    for pg in sorted((j.get('query') or {}).get('pages', {}).values(), key=lambda x: x.get('index', 0)):
        ii = (pg.get('imageinfo') or [{}])[0]
        if ii.get('mime') not in ('image/jpeg', 'image/png'): continue
        w, h = ii.get('width', 0), ii.get('height', 0)
        if not w or w / max(h, 1) < 1.25: continue
        out.append(dict(t=pg['title'], thumb=ii.get('thumburl'), lic=((ii.get('extmetadata') or {}).get('LicenseShortName') or {}).get('value', '')))
    return out
def wide(im, W, H):
    im = im.convert('RGB'); r = max(W / im.width, H / im.height)
    im = im.resize((round(im.width * r) + 1, round(im.height * r) + 1), Image.LANCZOS)
    x, y = (im.width - W) // 2, (im.height - H) // 2
    return im.crop((x, y, x + W, y + H))
def find(out):
    os.makedirs(out, exist_ok=True); allc = {}
    for kid, name, qs in KINDS:
        seen, c = set(), []
        for q in qs:
            for r in search(q):
                if r['t'] not in seen and r['thumb']: seen.add(r['t']); c.append(r)
        c = c[:20]; allc[kid] = c
        sheet = Image.new('RGB', (5 * 324, 4 * 200), 'black'); d = ImageDraw.Draw(sheet)
        for i, r in enumerate(c):
            try: im = wide(Image.open(io.BytesIO(get(r['thumb']))), 320, 180)
            except Exception as e: print('skip', r['t'], e); continue
            x, y = (i % 5) * 324, (i // 5) * 200
            sheet.paste(im, (x, y)); d.rectangle((x, y, x + 34, y + 20), fill='black'); d.text((x + 5, y + 4), str(i), fill='yellow')
        sheet.save(f'{out}/cand_{kid}.jpg', quality=82); print(kid, len(c))
    json.dump(allc, open(f'{out}/cand.json', 'w'), ensure_ascii=False, indent=0)
def make(out):
    os.makedirs(out, exist_ok=True)
    chosen = json.load(open('tool/bg_chosen.json')); index = []
    names = {k: n for k, n, _ in KINDS}
    for kid, titles in chosen.items():
        for n, t in enumerate(titles):
            p = dict(action='query', format='json', titles=t, prop='imageinfo', iiprop='url', iiurlwidth='1920')
            j = json.loads(get(API + urllib.parse.urlencode(p)))
            ii = list(j['query']['pages'].values())[0]['imageinfo'][0]
            im = wide(Image.open(io.BytesIO(get(ii.get('thumburl') or ii['url']))), 1600, 900)
            # a little darker, so white letters read on any of them
            lum = sum(im.resize((8, 8)).convert('L').getdata()) / 64
            im = ImageEnhance.Brightness(im).enhance(0.62 if lum > 110 else 0.74 if lum > 70 else 0.9)
            fid = f'{kid}{n + 1}'
            im.save(f'{out}/{fid}.jpg', quality=80, optimize=True, progressive=True)
            im.resize((320, 180), Image.LANCZOS).save(f'{out}/{fid}_t.jpg', quality=72)
            index.append(dict(id=fid, k=kid, kn=names[kid], src=t))
            print(fid, os.path.getsize(f'{out}/{fid}.jpg'))
    json.dump(dict(v=1, items=index), open(f'{out}/index.json', 'w'), ensure_ascii=False)
if __name__ == '__main__':
    (find if sys.argv[1] == 'find' else make)(sys.argv[2])
