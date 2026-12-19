"""The wide picture at the head of the Google Play page (1024x500): the name, a line under it,
and three tilted phones with the strongest pages.
usage: play_banner.py <shots dir> <out file>"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
W, H, S = 1024, 500, 2          # drawn twice as large, then made smaller, for clean edges
BOLD = os.environ.get('BOLD', 'assets/fonts/Tajawal-Bold.ttf')
ICON = os.environ.get('ICON', 'assets/images/logo.png')


def font(size):
    return ImageFont.truetype(BOLD, size * S, layout_engine=ImageFont.Layout.RAQM)


c = Image.new('RGBA', (W * S, H * S))
d = ImageDraw.Draw(c)
top, bot = (250, 246, 238), (238, 229, 211)
for y in range(H * S):
    t = y / (H * S)
    d.line([(0, y), (W * S, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))


def phone(path, width):
    shot = Image.open(path).convert('RGB')
    sw = width
    sh = int(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    b, rad = int(sw * 0.032), int(sw * 0.13)
    fw, fh = sw + 2 * b, sh + 2 * b
    body = Image.new('RGBA', (fw, fh), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rounded_rectangle([0, 0, fw - 1, fh - 1], rad + b, fill=(196, 152, 78, 255))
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
    sh.paste((30, 20, 8, 255), (x + 14 * S, y + 22 * S), r.split()[3].point(lambda v: int(v * 0.40)))
    c.alpha_composite(sh.filter(ImageFilter.GaussianBlur(18 * S)))
    c.paste(r, (x, y), r)


# three phones on the left: the middle one in front
shots = [os.path.join(SRC, f'phone_{n}.jpg') for n in ('03_browse', '01_mushaf', '02_tasmee')]
shots = [p for p in shots if os.path.exists(p)]
pw = 190 * S
if len(shots) == 3:
    put(phone(shots[0], int(pw * 0.86)), 120 * S, 330 * S, 10)
    put(phone(shots[2], int(pw * 0.86)), 420 * S, 330 * S, -10)
    put(phone(shots[1], pw), 270 * S, 300 * S, 0)
elif shots:
    put(phone(shots[0], pw), 270 * S, 300 * S, -6)

# the name and the line under it on the right
isz = 92 * S
ic = Image.open(ICON).convert('RGBA').resize((isz, isz), Image.LANCZOS)
m = Image.new('L', (isz, isz), 0)
ImageDraw.Draw(m).rounded_rectangle([0, 0, isz - 1, isz - 1], int(isz * 0.23), fill=255)
cx = 770 * S
c.paste(ic, (cx - isz // 2, 70 * S), m)
d = ImageDraw.Draw(c)
d.text((cx, 182 * S), 'تبيان القرآن', font=font(58), fill=(52, 36, 16), anchor='ma', direction='rtl', language='ar')
d.text((cx, 268 * S), 'القرآن الكريم', font=font(34), fill=(150, 108, 44), anchor='ma', direction='rtl', language='ar')
d.text((cx, 322 * S), 'مصحف · تسميع · تفسير · تلاوات', font=font(24), fill=(110, 96, 74), anchor='ma', direction='rtl', language='ar')
d.text((cx, 370 * S), 'Quran Kareem', font=font(22), fill=(150, 130, 100), anchor='ma')
c.convert('RGB').resize((W, H), Image.LANCZOS).save(OUT)
print('made', OUT)
