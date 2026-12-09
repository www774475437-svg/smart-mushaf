"""The Apple TV asset catalog: the layered app icon, the top-shelf pictures and the app's mark.
usage: make_assets.py <logo.png> <out Assets.xcassets> [font.ttf]"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

LOGO, OUT = sys.argv[1], sys.argv[2]
FONT = sys.argv[3] if len(sys.argv) > 3 else None
INFO = {'author': 'xcode', 'version': 1}
logo = Image.open(LOGO).convert('RGBA')


def wj(path, obj):
    os.makedirs(path, exist_ok=True)
    json.dump(obj, open(os.path.join(path, 'Contents.json'), 'w'), indent=1)


def ground(w, h):
    g = Image.new('RGB', (w, h))
    d = ImageDraw.Draw(g)
    for y in range(h):
        t = y / h
        d.line([(0, y), (w, y)], fill=(int(34 - 22 * t), int(26 - 18 * t), int(18 - 12 * t)))
    lay = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    r = max(40, h // 3)
    for row in range(-1, h // r + 2):
        for col in range(-1, w // r + 2):
            cx, cy = col * r + (r // 2 if row % 2 else 0), int(row * r * 0.866)
            ld.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(214, 170, 90, 30), width=max(1, h // 200))
    g.paste(lay, (0, 0), lay)
    return g


def front(w, h):
    """The mark in the middle, its own layer so the TV moves it a little over the ground."""
    f = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    s = int(h * 0.74)
    m = logo.resize((s, s), Image.LANCZOS)
    mask = Image.new('L', (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, s - 1, s - 1], int(s * 0.22), fill=255)
    m.putalpha(mask)
    sh = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    sh.paste((0, 0, 0, 150), ((w - s) // 2 + h // 40, (h - s) // 2 + h // 25), mask)
    f = Image.alpha_composite(f, sh.filter(ImageFilter.GaussianBlur(h // 30)))
    f.paste(m, ((w - s) // 2, (h - s) // 2), m)
    return f


def stack(path, size, scales):
    w0, h0 = size
    wj(path, {'info': INFO, 'layers': [{'filename': 'Front.imagestacklayer'}, {'filename': 'Back.imagestacklayer'}]})
    for name, make in (('Front', front), ('Back', ground)):
        lp = os.path.join(path, name + '.imagestacklayer')
        wj(lp, {'info': INFO})
        ip = os.path.join(lp, 'Content.imageset')
        imgs = []
        for sc in scales:
            fn = f'{name.lower()}@{sc}x.png'
            im = make(w0 * sc, h0 * sc)
            (im if name == 'Front' else im.convert('RGB')).save(os.path.join(ip if os.makedirs(ip, exist_ok=True) is None else ip, fn))
            imgs.append({'idiom': 'tv', 'scale': f'{sc}x', 'filename': fn})
        wj(ip, {'images': imgs, 'info': INFO})


def shelf(path, size):
    w0, h0 = size
    os.makedirs(path, exist_ok=True)
    imgs = []
    for sc in (1, 2):
        w, h = w0 * sc, h0 * sc
        g = ground(w, h).convert('RGBA')
        g = Image.alpha_composite(g, front(int(h * 1.0), h).crop((0, 0, h, h)).resize((h, h)) if False else g)
        s = int(h * 0.56)
        m = logo.resize((s, s), Image.LANCZOS)
        mask = Image.new('L', (s, s), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, s - 1, s - 1], int(s * 0.22), fill=255)
        x = w - s - int(w * 0.08)
        g.paste(m, (x, (h - s) // 2), mask)
        if FONT:
            d = ImageDraw.Draw(g)
            f1 = ImageFont.truetype(FONT, int(h * 0.17), layout_engine=ImageFont.Layout.RAQM)
            f2 = ImageFont.truetype(FONT, int(h * 0.075), layout_engine=ImageFont.Layout.RAQM)
            tx = x - int(w * 0.04)
            d.text((tx, int(h * 0.36)), 'تبيان القرآن', font=f1, fill=(245, 234, 214), anchor='rm', direction='rtl', language='ar')
            d.text((tx, int(h * 0.62)), 'استمع إلى القرآن الكريم بأصوات كبار القرّاء', font=f2, fill=(214, 170, 90), anchor='rm', direction='rtl', language='ar')
        fn = f'shelf@{sc}x.png'
        g.convert('RGB').save(os.path.join(path, fn))
        imgs.append({'idiom': 'tv', 'scale': f'{sc}x', 'filename': fn})
    wj(path, {'images': imgs, 'info': INFO})


wj(OUT, {'info': INFO})
B = os.path.join(OUT, 'App Icon & Top Shelf Image.brandassets')
wj(B, {'info': INFO, 'assets': [
    {'filename': 'App Icon - App Store.imagestack', 'idiom': 'tv', 'role': 'primary-app-icon', 'size': '1280x768'},
    {'filename': 'App Icon.imagestack', 'idiom': 'tv', 'role': 'primary-app-icon', 'size': '400x240'},
    {'filename': 'Top Shelf Image Wide.imageset', 'idiom': 'tv', 'role': 'top-shelf-image-wide', 'size': '2320x720'},
    {'filename': 'Top Shelf Image.imageset', 'idiom': 'tv', 'role': 'top-shelf-image', 'size': '1920x720'}]})
stack(os.path.join(B, 'App Icon.imagestack'), (400, 240), (1, 2))
stack(os.path.join(B, 'App Icon - App Store.imagestack'), (1280, 768), (1,))
shelf(os.path.join(B, 'Top Shelf Image.imageset'), (1920, 720))
shelf(os.path.join(B, 'Top Shelf Image Wide.imageset'), (2320, 720))
mk = os.path.join(OUT, 'Mark.imageset')
os.makedirs(mk, exist_ok=True)
logo.convert('RGB').resize((512, 512), Image.LANCZOS).save(os.path.join(mk, 'mark.png'))
wj(mk, {'images': [{'idiom': 'universal', 'filename': 'mark.png'}], 'info': INFO})
print('tv assets made')
