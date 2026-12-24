"""The guide cards of «اسأل تبيان»: for a question about a place in the app, a piece cut from that page itself, numbered
marks on what is to be pressed, and the steps in words under it, in the letters of the store pictures.
usage: guide_cards.py <shots dir> <out dir>      (the shots are the app's own pages, 660 wide)"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
BOLD = os.environ.get('BOLD', 'assets/fonts/Tajawal-Bold.ttf')
MED = os.environ.get('MED', 'assets/fonts/Tajawal-Medium.ttf')
ICON = os.environ.get('ICON', 'assets/images/logo.png')
W, H = 1080, 1350
INK, SOFT, GOLD, GOLD2 = (44, 34, 22), (122, 104, 82), (176, 132, 62), (206, 166, 96)
os.makedirs(OUT, exist_ok=True)

# name, title, shot, the piece cut (in the shot's own points), steps: (words, where its mark sits in the shot or None)
CARDS = [
    ('mushaf', 'صفحة المصحف', '01_mushaf', (0, 520, 660, 1090), [
        ('اضغط الآية ضغطة مطوّلة: تفسيرها ومشاركتها وسماعها', (606, 650)),
        ('اضغط الكلمة مرتين: معناها من غريب القرآن', (630, 725)),
        ('باعد بين إصبعين: يكبر الخط وتظهر ألوان التجويد', (630, 880))]),
    ('tasmee', 'تسميع حفظك', '02_tasmee', (0, 960, 660, 1390), [
        ('من «تصفح» افتح «الحفظ والتسميع» ثم «التسميع بالصوت»', None),
        ('اضغط «ابدأ التسميع» واقرأ من حفظك', (478, 1256)),
        ('إن نسيت اضغط «ذكّرني» فتظهر الكلمة التالية', (152, 1256)),
        ('زر «إعادة» يبدأ الصفحة من أولها', (570, 1256))]),
    ('browse', 'أقسام «تصفح»', '03_browse', (0, 190, 660, 800), [
        ('الأذكار: الصباح والمساء والنوم وسائر الأحوال', (374, 238)),
        ('الأدعية من القرآن والسنة', (50, 238)),
        ('الختمة: يقسم لك التطبيق المصحف على أيامك', (50, 562)),
        ('وتحتها أوقات الصلاة، ثم بطاقة «اليوم» لوِردك', None)]),
    ('ayah', 'بطاقة الآية', '04_ayah', (0, 824, 660, 1380), [
        ('اضغط الآية في المصحف ضغطة مطوّلة فتُفتح بطاقتها', None),
        ('الفواصل: ضع علامة ملوّنة على الآية', (356, 1006)),
        ('تشغيل: استمع من هذه الآية', (356, 1176)),
        ('«المزيد» للمشاركة والنسخ، والتفسير في أسفل البطاقة', (536, 854))]),
    ('listen', 'الاستماع إلى التلاوة', '05_listen', (0, 280, 660, 830), [
        ('اضغط «تغيير» لاختيار القارئ', (164, 364)),
        ('«من حيث وقفت» يكمل التلاوة من موضعك', (324, 448)),
        ('كل السور بصوت القارئ الذي اخترته', (124, 670)),
        ('حمّل السورة لتسمعها بلا إنترنت', None)]),
    ('library', 'المكتبة', '06_library', (0, 290, 660, 950), [
        ('«متابعة القراءة» تفتح المصحف حيث وقفت', (170, 508)),
        ('«الرواية» لقراءة ورش وقالون وغيرهما', (484, 556)),
        ('اضغط غلاف الكتاب: يُحمَّل مرة ثم يُقرأ بلا إنترنت', (374, 712))]),
    ('prayer', 'أوقات الصلاة', '07_prayer', (0, 620, 660, 1110), [
        ('أوقات الصلاة في أعلى «تصفح»، اضغطها لفتح صفحتها', None),
        ('اضغط الجرس تحت الصلاة لتشغيل تنبيهها أو إيقافه', (616, 784)),
        ('«القبلة والمساجد» لاتجاه القبلة والمساجد القريبة', (390, 952))]),
    ('adhkar', 'الأذكار', '08_adhkar', (0, 390, 660, 1000), [
        ('ابحث عن الذكر بكلمة منه', (330, 426)),
        ('أو اختر بابه: الصباح والمساء، النوم، بعد الصلاة', (362, 592)),
        ('لكل ذكر عدّاد تضغطه بعدد مرّاته', None)]),
    ('durar', 'درر', '09_durar', (0, 300, 660, 772), [
        ('اقتباسات القرّاء من القرآن وكتب أهل العلم بمصادرها', None),
        ('اضغط اسم الكتاب لفتح موضع الاقتباس فيه', (120, 636)),
        ('احفظ ما يعجبك بالعلامة', (174, 748)),
        ('وانسخه أو شاركه', (80, 748))]),
    ('night', 'المظهر الليلي', '10_night', (0, 780, 660, 1300), [
        ('من «تصفح» افتح «المزيد» ثم «الإعدادات»', None),
        ('اختر الوضع الداكن أو الفاتح', None),
        ('ومنها أيضًا لون التطبيق ولغة الواجهة', None)]),
    ('watch', 'المشاهدة', '12_watch', (0, 100, 660, 700), [
        ('في صفحة القارئ اضغط «مشاهدة»', (116, 150)),
        ('تتابع الآياتُ صوتَ القارئ كلمة كلمة', (36, 400)),
        ('واختر الخلفية من «النماذج» تحتها', None)]),
    ('riwaya', 'الروايات', '14_riwaya', (0, 700, 660, 1310), [
        ('من «المكتبة» اضغط «الرواية» على بطاقة المصحف', None),
        ('اختر الرواية، وتُنزَّل مرة واحدة', (134, 824)),
        ('تُعرض في مكان المصحف نفسه، وللعودة اختر رواية حفص', None)]),
]


def font(path, size):
    return ImageFont.truetype(path, size, layout_engine=ImageFont.Layout.RAQM)


def ground():
    top, bot = (251, 247, 240), (242, 234, 219)
    g = Image.new('RGB', (W, H))
    d = ImageDraw.Draw(g)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
    lay = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    r = W // 5
    for row in range(-1, H // r + 2):
        for col in range(-1, W // r + 2):
            cx, cy = col * r + (r // 2 if row % 2 else 0), int(row * r * 0.866)
            ld.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(150, 110, 50, 26), width=2)
    g.paste(lay, (0, 0), lay)
    return g


def dot(img, cx, cy, n, r, ring=True):
    """A numbered mark: gold, a white ring around it, a soft shadow under it."""
    S = 4
    box = (r + 14) * 2
    m = Image.new('RGBA', (box * S, box * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(m)
    c = box * S // 2
    if ring:
        sh = Image.new('RGBA', m.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse([c - (r + 4) * S, c - (r + 1) * S, c + (r + 4) * S, c + (r + 7) * S], fill=(40, 26, 8, 110))
        m = sh.filter(ImageFilter.GaussianBlur(5 * S))
        d = ImageDraw.Draw(m)
        d.ellipse([c - (r + 5) * S, c - (r + 5) * S, c + (r + 5) * S, c + (r + 5) * S], fill=(255, 255, 255, 255))
    d.ellipse([c - r * S, c - r * S, c + r * S, c + r * S], fill=GOLD + (255,))
    f = font(BOLD, int(r * 1.18) * S)
    d.text((c, c + int(r * 0.10) * S), str(n), font=f, fill=(255, 255, 255, 255), anchor='mm')
    m = m.resize((box, box), Image.LANCZOS)
    img.paste(m, (int(cx - box / 2), int(cy - box / 2)), m)


def wrap(d, text, f, width):
    words, lines, cur = text.split(' '), [], ''
    for w in words:
        t = (cur + ' ' + w).strip()
        if d.textlength(t, font=f, direction='rtl', language='ar') <= width or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = w
    lines.append(cur)
    return lines


def card(name, title, shot, box, steps):
    g = ground()
    d = ImageDraw.Draw(g)
    M = 64
    # the head: the app's mark and name at one side, the title at the other
    ic = Image.open(ICON).convert('RGBA').resize((64, 64), Image.LANCZOS)
    msk = Image.new('L', (64, 64), 0)
    ImageDraw.Draw(msk).rounded_rectangle([0, 0, 63, 63], 15, fill=255)
    g.paste(ic, (M, 70), msk)
    d.text((M + 78, 104), 'تبيان القرآن', font=font(MED, 30), fill=SOFT, anchor='lm', direction='rtl', language='ar')
    d.text((W - M, 104), title, font=font(BOLD, 66), fill=INK, anchor='rm', direction='rtl', language='ar')
    d.line([(M, 172), (W - M, 172)], fill=(206, 190, 160), width=2)

    # the steps, measured first: the piece takes what is left above them
    fs = font(MED, 38)
    rows = [wrap(d, s[0], fs, W - 2 * M - 86) for s in steps]
    lh, gap = 54, 26
    sh_h = sum(len(r) * lh for r in rows) + gap * (len(rows) - 1)
    top, bottom = 204, H - 70 - sh_h - 44
    # the piece cut from the page
    im = Image.open(os.path.join(SRC, shot + '.jpg')).convert('RGB').crop(box)
    k = min((W - 2 * M) / im.width, (bottom - top) / im.height)
    pw, ph = int(im.width * k), int(im.height * k)
    im = im.resize((pw, ph), Image.LANCZOS)
    px, py = (W - pw) // 2, top + (bottom - top - ph) // 2
    rad = 40
    shd = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shd).rounded_rectangle([px + 4, py + 16, px + pw - 4, py + ph + 22], rad, fill=(70, 46, 14, 70))
    shd = shd.filter(ImageFilter.GaussianBlur(22))
    g.paste(shd, (0, 0), shd)
    S = 3
    mk = Image.new('L', (pw * S, ph * S), 0)
    ImageDraw.Draw(mk).rounded_rectangle([0, 0, pw * S - 1, ph * S - 1], rad * S, fill=255)
    g.paste(im, (px, py), mk.resize((pw, ph), Image.LANCZOS))
    rim = Image.new('RGBA', (pw * S, ph * S), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle([S, S, pw * S - 1 - S, ph * S - 1 - S], rad * S, outline=GOLD2 + (255,), width=2 * S)
    rim = rim.resize((pw, ph), Image.LANCZOS)
    g.paste(rim, (px, py), rim)
    for i, (_, at) in enumerate(steps):
        if at:
            dot(g, px + (at[0] - box[0]) * k, py + (at[1] - box[1]) * k, i + 1, 25)
    # the steps in words
    d = ImageDraw.Draw(g)
    y = H - 70 - sh_h
    for i, r in enumerate(rows):
        dot(g, W - M - 27, y + lh // 2 - 2, i + 1, 25, ring=False)
        d = ImageDraw.Draw(g)
        for ln in r:
            d.text((W - M - 74, y + lh // 2), ln, font=fs, fill=INK, anchor='rm', direction='rtl', language='ar')
            y += lh
        y += gap
    g.save(os.path.join(OUT, name + '.jpg'), quality=88)


for c in CARDS:
    card(*c)
print(len(CARDS))
