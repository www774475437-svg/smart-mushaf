#!/usr/bin/env python3
"""Short moving backgrounds for «المشاهدة» (waves, clouds, water…), from Wikimedia Commons: CC0 or public
domain only, with no people and no animals in them. They are not put inside the app: each lives on the
watch-bg branch and is brought to the phone only when it is chosen.

  python3 tool/bg_video.py find out/        candidates: three frames of each on numbered sheets, to look at
  python3 tool/bg_video.py make out/ lib/   the chosen ones (tool/bg_videos.json) cut into short seamless
                                            loops, small and quiet, added to the library already in lib/
"""
import io, json, os, subprocess, sys, time, urllib.parse, urllib.request
from PIL import Image, ImageDraw

UA = {'User-Agent': 'TibyanQuranBackgrounds/1.0 (https://github.com/www774475437-svg/smart-mushaf)'}
API = 'https://commons.wikimedia.org/w/api.php?'
FREE = 'haswbstatement:P275=Q6938433|P6216=Q19652'
KINDS = [
    ('sea', 'بحر', ['ocean waves beach', 'sea waves shore', 'waves rocks coast']),
    ('sky', 'سماء وغيوم', ['clouds timelapse', 'clouds moving sky', 'sunset clouds timelapse']),
    ('water', 'أنهار وشلالات', ['waterfall', 'river stream water flowing', 'mountain stream']),
    ('night', 'ليل ونجوم', ['night sky timelapse stars', 'milky way timelapse']),
    ('forest', 'أشجار وضباب', ['forest fog', 'trees wind leaves']),
    ('rain', 'مطر', ['rain drops water', 'rain window']),
]


def get(url, tries=4):
    for k in range(tries):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120).read()
        except Exception:
            if k == tries - 1:
                raise
            time.sleep(2 * (k + 1))


def search(q, n=14):
    p = dict(action='query', format='json', generator='search', gsrnamespace='6', gsrlimit=str(n),
             gsrsearch=f'{q} filetype:video {FREE}', prop='imageinfo',
             iiprop='url|size|mime|extmetadata', iiextmetadatafilter='LicenseShortName')
    j = json.loads(get(API + urllib.parse.urlencode(p)))
    out = []
    for pg in sorted((j.get('query') or {}).get('pages', {}).values(), key=lambda x: x.get('index', 0)):
        ii = (pg.get('imageinfo') or [{}])[0]
        w, h, d = ii.get('width', 0), ii.get('height', 0), ii.get('duration', 0) or 0
        if not w or w < 1000 or w / max(h, 1) < 1.3:
            continue
        out.append(dict(t=pg['title'], url=ii.get('url'), w=w, h=h, d=round(float(d), 1),
                        lic=((ii.get('extmetadata') or {}).get('LicenseShortName') or {}).get('value', '')))
    return out


def frames(path, dur, n=3):
    """n still frames spread over the clip, small."""
    ims = []
    for k in range(n):
        t = max(0.2, dur * (k + 0.5) / n) if dur else 0.5 + k * 2
        r = subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(t), '-i', path, '-frames:v', '1', '-vf', 'scale=320:-2', '-f', 'image2pipe', '-vcodec', 'mjpeg', '-'],
                           capture_output=True)
        if r.stdout:
            ims.append(Image.open(io.BytesIO(r.stdout)).convert('RGB'))
    return ims


def find(out):
    os.makedirs(out, exist_ok=True)
    allc = {}
    for kid, name, qs in KINDS:
        seen, c = set(), []
        for q in qs:
            for r in search(q):
                if r['t'] not in seen and r['url']:
                    seen.add(r['t'])
                    c.append(r)
        c = c[:12]
        allc[kid] = c
        sheet = Image.new('RGB', (3 * 324, len(c) * 184 + 4), 'black')
        d = ImageDraw.Draw(sheet)
        for i, r in enumerate(c):
            tmp = f'/tmp/cand_{kid}_{i}'
            try:
                open(tmp, 'wb').write(get(r['url']))
                for k, im in enumerate(frames(tmp, r['d'])):
                    im = im.resize((320, 180))
                    sheet.paste(im, (k * 324, i * 184))
            except Exception as e:
                print('skip', r['t'], e)
            finally:
                try:
                    os.remove(tmp)
                except OSError:
                    pass
            d.rectangle((0, i * 184, 60, i * 184 + 20), fill='black')
            d.text((4, i * 184 + 4), f'{i} {r["d"]}s', fill='yellow')
        sheet.save(f'{out}/vcand_{kid}.jpg', quality=80)
        print(kid, len(c))
    json.dump(allc, open(f'{out}/vcand.json', 'w'), ensure_ascii=False, indent=0)


def make(out, lib):
    """Each chosen clip: a few seconds from where it is calm, the end crossfaded into the start so the loop
    has no seam, 960 wide, no sound, small."""
    chosen = json.load(open('tool/bg_videos.json'))
    names = {k: n for k, n, _ in KINDS}
    idx_path = os.path.join(lib, 'index.json')
    index = json.load(open(idx_path)) if os.path.exists(idx_path) else dict(v=1, items=[])
    items = [e for e in index['items'] if e.get('t') != 'vid']
    os.makedirs(os.path.join(lib, 'v'), exist_ok=True)
    for kid, clips in chosen.items():
        for n, c in enumerate(clips):
            t, start, length = c['t'], float(c.get('s', 0)), float(c.get('len', 8))
            p = dict(action='query', format='json', titles=t, prop='imageinfo', iiprop='url')
            j = json.loads(get(API + urllib.parse.urlencode(p)))
            url = list(j['query']['pages'].values())[0]['imageinfo'][0]['url']
            src = f'/tmp/src_{kid}{n}'
            open(src, 'wb').write(get(url))
            fid = f'v{kid}{n + 1}'
            dst = os.path.join(lib, 'v', fid + '.mp4')
            fade = 1.2
            # the clip, then its first second laid over its last, so the end flows into the start
            vf = ('[0:v]trim=start={s}:duration={L},setpts=PTS-STARTPTS,scale=960:540:force_original_aspect_ratio=increase,crop=960:540,fps=30,split[a][b];'
                  '[a]trim=start={f}:duration={m},setpts=PTS-STARTPTS[body];'
                  '[b]trim=start=0:duration={f},setpts=PTS-STARTPTS[head];'
                  '[0:v]trim=start={e}:duration={f},setpts=PTS-STARTPTS,scale=960:540:force_original_aspect_ratio=increase,crop=960:540,fps=30[tail];'
                  '[tail][head]xfade=transition=fade:duration={f}:offset=0[seam];'
                  '[body][seam]concat=n=2:v=1:a=0,eq=brightness=-0.04:saturation=0.95,format=yuv420p[v]').format(
                s=start, L=length, f=fade, m=length - fade, e=start + length)
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', src, '-filter_complex', vf, '-map', '[v]', '-an',
                            '-c:v', 'libx264', '-preset', 'slow', '-crf', '30', '-profile:v', 'main', '-movflags', '+faststart', dst], check=True)
            r = subprocess.run(['ffmpeg', '-v', 'error', '-ss', '1', '-i', dst, '-frames:v', '1', '-vf', 'scale=320:180', '-q:v', '5', os.path.join(lib, 'v', fid + '_t.jpg'), '-y'])
            os.remove(src)
            items.append(dict(id=fid, t='vid', k=kid, kn=names.get(kid, kid), src=t))
            print(fid, os.path.getsize(dst))
    # the moving ones first, then the pictures
    vids = [e for e in items if e.get('t') == 'vid']
    index['items'] = vids + [e for e in items if e.get('t') != 'vid']
    json.dump(index, open(idx_path, 'w'), ensure_ascii=False)
    # contact sheet to look at the result
    sheet = Image.new('RGB', (4 * 324, ((len(vids) + 3) // 4) * 184 + 4), 'black')
    for i, e in enumerate(vids):
        im = Image.open(os.path.join(lib, 'v', e['id'] + '_t.jpg')).convert('RGB')
        sheet.paste(im, ((i % 4) * 324, (i // 4) * 184))
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, 'made.jpg'), quality=80)


if __name__ == '__main__':
    if sys.argv[1] == 'find':
        find(sys.argv[2])
    else:
        make(sys.argv[2], sys.argv[3])
