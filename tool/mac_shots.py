"""Mac App Store pictures (2880x1800): each section of the app, as drawn by the app itself, in a Mac window with a line of words.
Reads shots/shot_<tab>.png (made with --dart-define=SHOTS=1), writes mac_store/<n>.png."""
import glob, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 2880, 1800
BOLD = os.environ.get('BOLD', 'assets/fonts/Tajawal-Bold.ttf')
REG = os.environ.get('REG', 'assets/fonts/Tajawal-Medium.ttf')
# tab numbers as in lib/ui/common.dart (read from there so they stay right)
import re
tabs = {k: int(v) for k, v in re.findall(r'(kTab\w+) = (\d+)', open('lib/ui/common.dart', encoding='utf-8').read())}
words = [
    ('kTabMushaf', 'المصحف بين يديك', 'صفحات المصحف بخط واضح، مع التفسير وأسباب النزول'),
    ('kTabBrowse', 'كل ما تحتاجه في صفحة واحدة', 'الأذكار والأدعية وأوقات الصلاة والتسميع والختمة'),
    ('kTabListen', 'استمع إلى كبار القرّاء', 'السور كاملة بأصوات من تحب، مع متابعة الآيات'),
    ('kTabLibrary', 'مكتبة كتب أهل العلم', 'كتب الحديث وفضائل القرآن والتجويد في مكان واحد'),
]
os.makedirs('mac_store', exist_ok=True)
n = 0
for key, title, sub in words:
    f = f'shots/shot_{tabs.get(key, -1)}.png'
    if not os.path.exists(f):
        print('missing', key, f)
        continue
    shot = Image.open(f).convert('RGB')
    # background: a soft warm paper colour, lighter at the top
    bg = Image.new('RGB', (W, H))
    d = ImageDraw.Draw(bg)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=(int(247 - 14 * t), int(242 - 18 * t), int(232 - 26 * t)))
    # the window: the app's picture under a Mac title bar
    wh = 1560
    ww = int(shot.width * (wh - 56) / shot.height)
    shot = shot.resize((ww, wh - 56), Image.LANCZOS)
    win = Image.new('RGB', (ww, wh), (236, 233, 228))
    win.paste(shot, (0, 56))
    wd = ImageDraw.Draw(win)
    for i, c in enumerate([(255, 95, 87), (254, 188, 46), (40, 200, 64)]):
        wd.ellipse([22 + i * 34, 19, 40 + i * 34, 37], fill=c)
    tf = ImageFont.truetype(REG, 26, layout_engine=ImageFont.Layout.RAQM)
    wd.text((ww // 2, 28), 'تبيان القرآن', font=tf, fill=(90, 85, 78), anchor='mm', direction='rtl', language='ar')
    mask = Image.new('L', (ww, wh), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, ww - 1, wh - 1], 26, fill=255)
    x, y = 260, (H - wh) // 2
    sh = Image.new('L', (W, H), 0)
    ImageDraw.Draw(sh).rounded_rectangle([x, y + 24, x + ww, y + wh + 24], 30, fill=110)
    sh = sh.filter(ImageFilter.GaussianBlur(40))
    bg.paste((60, 45, 25), (0, 0), sh)
    bg.paste(win, (x, y), mask)
    # the words, on the right (Arabic reads from the right)
    d = ImageDraw.Draw(bg)
    right = W - 220
    left = x + ww + 120
    size = 112
    while True:
        bf = ImageFont.truetype(BOLD, size, layout_engine=ImageFont.Layout.RAQM)
        if d.textlength(title, font=bf, direction='rtl', language='ar') <= right - left or size < 60:
            break
        size -= 4
    sf = ImageFont.truetype(REG, 58, layout_engine=ImageFont.Layout.RAQM)
    # the second line wraps by words to fit
    lines, cur = [], ''
    for wd_ in sub.split():
        t = (cur + ' ' + wd_).strip()
        if d.textlength(t, font=sf, direction='rtl', language='ar') > right - left and cur:
            lines.append(cur)
            cur = wd_
        else:
            cur = t
    lines.append(cur)
    ty = H // 2 - 120 - 45 * (len(lines) - 1)
    d.text((right, ty), title, font=bf, fill=(58, 40, 18), anchor='rs', direction='rtl', language='ar')
    d.rounded_rectangle([right - 150, ty + 66, right, ty + 78], 6, fill=(184, 140, 64))
    for i, ln in enumerate(lines):
        d.text((right, ty + 160 + i * 92), ln, font=sf, fill=(95, 78, 55), anchor='rs', direction='rtl', language='ar')
    n += 1
    bg.save(f'mac_store/{n}.png')
    print('made', n, key)
if n == 0:
    sys.exit('no pictures')
