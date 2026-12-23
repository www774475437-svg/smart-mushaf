"""The wide picture at the head of the Google Play page (1024x500): a deep ground with a gold
lattice, the name in light and gold, and three tilted phones with the strongest pages.
usage: play_banner.py <shots dir> <out file>
For another language (tool/world): NAME, LINE1, TAG, FOOT (the four lines), DIRN, LNG, BOLD, FIDX, NAME_FONT for the name in Latin
letters, and FOOT_FONT for the last line."""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
W, H, S = 1024, 500, 2          # drawn twice as large, then made smaller, for clean edges
BOLD = os.environ.get('BOLD', 'assets/fonts/Tajawal-Bold.ttf')
ICON = os.environ.get('ICON', 'assets/images/logo.png')


E = os.environ
DIRN, LNG, FIDX = E.get('DIRN', 'rtl'), E.get('LNG', 'ar'), int(E.get('FIDX', '0'))


def font(size, path=None):
    return ImageFont.truetype(path or BOLD, size * S, index=0 if path else FIDX, layout_engine=ImageFont.Layout.RAQM)


def line(d, cx, y, text, size, fill, maxw=235, path=None, **kw):
    """A centred line, made smaller until it fits the side of the picture."""
    if not text:
        return
    while size > 12 and d.textlength(text, font=font(size, path), **kw) > maxw * 2 * S:
        size -= 1
    d.text((cx, y), text, font=font(size, path), fill=fill, anchor='ma', **kw)


# the ground: the warm dark of the app's own cards, lighter where the phones stand
c = Image.new('RGBA', (W * S, H * S))
d = ImageDraw.Draw(c)
top, bot = (46, 38, 28), (16, 13, 10)
for y in range(H * S):
    t = y / (H * S)
    d.line([(0, y), (W * S, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
glow = Image.new('RGBA', c.size, (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse([-80 * S, 60 * S, 620 * S, 640 * S], fill=(214, 170, 90, 58))
c.alpha_composite(glow.filter(ImageFilter.GaussianBlur(90 * S)))
# the same lattice of crossing arcs as the other pictures, in gold
lay = Image.new('RGBA', c.size, (0, 0, 0, 0))
ld = ImageDraw.Draw(lay)
r = 96 * S
for row in range(-1, H * S // r + 3):
    for col in range(-1, W * S // r + 2):
        cx, cy = col * r + (r // 2 if row % 2 else 0), int(row * r * 0.866)
        ld.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(214, 170, 90, 40), width=2)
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
    bd.rounded_rectangle([0, 0, fw - 1, fh - 1], rad + b, fill=(214, 170, 90, 255))
    e = max(3, int(sw * 0.006))
    bd.rounded_rectangle([e, e, fw - 1 - e, fh - 1 - e], rad + b - e, fill=(22, 18, 14, 255))
    m = Image.new('L', (sw, sh), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, sw - 1, sh - 1], rad, fill=255)
    body.paste(shot, (b, b), m)
    return body


def put(img, cx, cy, angle):
    r = img.rotate(angle, resample=Image.BICUBIC, expand=True)
    x, y = int(cx - r.width / 2), int(cy - r.height / 2)
    sh = Image.new('RGBA', c.size, (0, 0, 0, 0))
    sh.paste((0, 0, 0, 255), (x + 14 * S, y + 22 * S), r.split()[3].point(lambda v: int(v * 0.55)))
    c.alpha_composite(sh.filter(ImageFilter.GaussianBlur(18 * S)))
    c.paste(r, (x, y), r)


def first(*names):
    for n in names:
        p = os.path.join(SRC, f'phone_{n}.jpg')
        if os.path.exists(p):
            return p
    return None


# three phones on the left: the mushaf in front, the watch page and the tasmee beside it
mid, left, right = first('01_mushaf'), first('12_watch', '03_browse'), first('02_tasmee', '13_tafsir', '05_listen')
pw = 190 * S
if mid and left and right:
    put(phone(left, int(pw * 0.86)), 120 * S, 335 * S, 10)
    put(phone(right, int(pw * 0.86)), 420 * S, 335 * S, -10)
    put(phone(mid, pw), 270 * S, 305 * S, 0)
elif mid:
    put(phone(mid, pw), 270 * S, 305 * S, -6)

# the name and the lines under it on the right
isz = 96 * S
ic = Image.open(ICON).convert('RGBA').resize((isz, isz), Image.LANCZOS)
m = Image.new('L', (isz, isz), 0)
ImageDraw.Draw(m).rounded_rectangle([0, 0, isz - 1, isz - 1], int(isz * 0.23), fill=255)
cx = 772 * S
ring = Image.new('RGBA', c.size, (0, 0, 0, 0))
ImageDraw.Draw(ring).rounded_rectangle([cx - isz // 2 - 3 * S, 58 * S - 3 * S, cx + isz // 2 + 3 * S, 58 * S + isz + 3 * S], int(isz * 0.25), fill=(214, 170, 90, 255))
c.alpha_composite(ring)
c.paste(ic, (cx - isz // 2, 58 * S), m)
d = ImageDraw.Draw(c)
kw = {'direction': DIRN, 'language': LNG}
line(d, cx, 176 * S, E.get('NAME', 'تبيان القرآن'), 62, (250, 244, 230), path=E.get('NAME_FONT'), **({'direction': 'ltr'} if E.get('NAME') else kw))
line(d, cx, 268 * S, E.get('LINE1', 'القرآن الكريم'), 36, (226, 186, 104), **kw)
# a thin gold rule, as under a printed heading
d.line([(cx - 120 * S, 330 * S), (cx + 120 * S, 330 * S)], fill=(214, 170, 90, 170), width=2 * S // 2)
line(d, cx, 346 * S, E.get('TAG', 'مصحف · تسميع · تفسير · تلاوات · روايات'), 22, (214, 200, 176), **kw)
if 'FOOT' in E:
    line(d, cx, 392 * S, E['FOOT'], 21, (170, 150, 118), path=E.get('FOOT_FONT'), direction='rtl', language='ar')
else:
    d.text((cx, 392 * S), 'Quran Kareem', font=font(21), fill=(170, 150, 118), anchor='ma')
c.convert('RGB').resize((W, H), Image.LANCZOS).save(OUT, **({'quality': 92, 'subsampling': 0} if OUT.endswith('.jpg') else {}))
print('made', OUT)
