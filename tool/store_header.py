"""The picture at the head of the App Store page (the product page header, 3840x1646): the same look
as the wide Google Play picture, made of the app's own pages: the deep ground with the gold lattice,
the app's mark and name in the middle (inside the band Apple keeps on every screen: 1646x661 at
1097,493), and tilted phones with the strongest pages at the sides.
usage: store_header.py <shots dir> <out file>   (BOLD, LATIN, ICON as in play_banner.py)"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
W, H = 3840, 1646
E = os.environ
BOLD = E.get('BOLD', 'assets/fonts/Tajawal-Bold.ttf')
LATIN = E.get('LATIN', BOLD)
ICON = E.get('ICON', 'assets/images/logo.png')
GOLD = (214, 170, 90)


def font(size, path=None):
    return ImageFont.truetype(path or BOLD, size, layout_engine=ImageFont.Layout.RAQM)


# the ground: the warm dark of the Google Play picture, lighter in the middle where the name stands
c = Image.new('RGBA', (W, H))
d = ImageDraw.Draw(c)
top, bot = (46, 38, 28), (16, 13, 10)
for y in range(H):
    t = y / H
    d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
small = Image.new('RGBA', (W // 4, H // 4), (0, 0, 0, 0))
ImageDraw.Draw(small).ellipse([W // 8 - 300, H // 8 - 170, W // 8 + 300, H // 8 + 190], fill=GOLD + (70,))
c.alpha_composite(small.filter(ImageFilter.GaussianBlur(70)).resize((W, H), Image.BICUBIC))
# the lattice of crossing arcs, in gold, as if printed
lay = Image.new('RGBA', c.size, (0, 0, 0, 0))
ld = ImageDraw.Draw(lay)
r = 316
for row in range(-1, H // r + 3):
    for col in range(-1, W // r + 2):
        cx, cy = col * r + (r // 2 if row % 2 else 0), int(row * r * 0.866)
        ld.ellipse([cx - r, cy - r, cx + r, cy + r], outline=GOLD + (44,), width=4)
c.alpha_composite(lay)


def phone(path, width):
    shot = Image.open(path).convert('RGB')
    sw = width
    sh = int(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    b, rad = int(sw * 0.032), int(sw * 0.13)
    fw, fh = sw + 2 * b, sh + 2 * b
    body = Image.new('RGBA', (fw, fh), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rounded_rectangle([0, 0, fw - 1, fh - 1], rad + b, fill=GOLD + (255,))
    e = max(3, int(sw * 0.006))
    bd.rounded_rectangle([e, e, fw - 1 - e, fh - 1 - e], rad + b - e, fill=(22, 18, 14, 255))
    m = Image.new('L', (sw, sh), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, sw - 1, sh - 1], rad, fill=255)
    body.paste(shot, (b, b), m)
    return body


def put(img, cx, cy, angle):
    rr = img.rotate(angle, resample=Image.BICUBIC, expand=True)
    x, y = int(cx - rr.width / 2), int(cy - rr.height / 2)
    # the shadow is made at a quarter of the size: a wide blur costs nothing there
    q = Image.new('L', (W // 4, H // 4), 0)
    a = rr.split()[3].resize((max(1, rr.width // 4), max(1, rr.height // 4)))
    q.paste(a.point(lambda v: int(v * 0.6)), ((x + 46) // 4, (y + 70) // 4))
    sh = Image.new('RGBA', c.size, (0, 0, 0, 255))
    sh.putalpha(q.filter(ImageFilter.GaussianBlur(15)).resize((W, H), Image.BICUBIC))
    c.alpha_composite(sh)
    c.paste(rr, (x, y), rr)


def first(*names):
    for n in names:
        p = os.path.join(SRC, f'phone_{n}.jpg')
        if os.path.exists(p):
            return p
    return None


# the phones stand at the sides, outside the middle band: the far ones smaller and more tilted
far_l, near_l = first('03_browse', '05_listen'), first('01_mushaf')
near_r, far_r = first('02_tasmee', '13_tafsir'), first('12_watch', '05_listen')
if far_l:
    put(phone(far_l, 500), 250, 960, 13)
if far_r:
    put(phone(far_r, 500), W - 250, 960, -13)
if near_l:
    put(phone(near_l, 590), 800, 900, 7)
if near_r:
    put(phone(near_r, 590), W - 800, 900, -7)

# the middle: the app's mark, its name and the line under it, all inside the kept band (y 493..1154)
cx = W // 2
isz = 210
ic = Image.open(ICON).convert('RGBA').resize((isz, isz), Image.LANCZOS)
m = Image.new('L', (isz, isz), 0)
ImageDraw.Draw(m).rounded_rectangle([0, 0, isz - 1, isz - 1], int(isz * 0.23), fill=255)
iy = 505
ring = Image.new('RGBA', c.size, (0, 0, 0, 0))
ImageDraw.Draw(ring).rounded_rectangle([cx - isz // 2 - 8, iy - 8, cx + isz // 2 + 8, iy + isz + 8], int(isz * 0.25), fill=GOLD + (255,))
c.alpha_composite(ring)
c.paste(ic, (cx - isz // 2, iy), m)
d = ImageDraw.Draw(c)
kw = {'direction': 'rtl', 'language': 'ar'}
d.text((cx, 760), E.get('NAME', 'تبيان القرآن'), font=font(196), fill=(250, 244, 230), anchor='ma', **kw)
d.text((cx, 1010), E.get('LINE1', 'القرآن الكريم'), font=font(108), fill=(226, 186, 104), anchor='ma', **kw)
# under the band, seen where the picture is shown whole: a thin gold rule and what the app holds
d.line([(cx - 400, 1200), (cx + 400, 1200)], fill=GOLD + (170,), width=4)
# its words stand apart with a small gold dot between them, drawn here so that no font is asked for it
words = [w.strip() for w in E.get('TAG', 'مصحف · تسميع · تفسير · تلاوات · روايات').split('·')]
tf, gap = font(72), 76
widths = [d.textlength(w, font=tf, **kw) for w in words]
x = cx + (sum(widths) + gap * (len(words) - 1)) / 2
for i, w in enumerate(words):
    d.text((x, 1238), w, font=tf, fill=(214, 200, 176), anchor='ra', **kw)
    x -= widths[i]
    if i < len(words) - 1:
        d.ellipse([x - gap / 2 - 7, 1238 + 20, x - gap / 2 + 7, 1238 + 34], fill=GOLD + (230,))
        x -= gap
d.text((cx, 1372), 'Quran Kareem', font=font(64, LATIN), fill=(170, 150, 118), anchor='ma')
c.convert('RGB').save(OUT)
print('made', OUT, c.size)
