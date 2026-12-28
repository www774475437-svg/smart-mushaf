"""Android's own shape for the app's icons (adaptive icons), made once here and kept in tool/res.

A plain square picture is cut by each phone into its own shape (Samsung's rounded square, a circle on
others), and the gold frame of the main icon showed as broken pieces at the edges. Here each icon is laid
on a larger ground of its own colours, with its frame left outside what any phone shows, so whatever the
shape, the edge is the icon's own dark ground and the book stands whole in the middle.
"""
import pathlib
from PIL import Image, ImageDraw, ImageFilter

RES = pathlib.Path('tool/res')
SIZES = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
N = 864  # worked large, then made smaller for each phone


def main_icon(src):
    """The main icon: its book on its own dark ground, without the gold frame."""
    im = Image.open(src).convert('RGB').resize((1024, 1024), Image.LANCZOS)
    s = round(N * 0.67)  # the book takes less than six tenths of the whole, inside what every shape shows
    off = (N - s) // 2
    # the ground carries on the icon's own ground: its brown above, deepening to its near-black below
    top, bottom = (62, 41, 28), (16, 11, 9)
    ground = Image.new('RGB', (N, N))
    d = ImageDraw.Draw(ground)
    for y in range(N):
        t = min(1.0, max(0.0, ((y - off) / s - 0.06) / 0.52))
        d.line([(0, y), (N, y)], fill=tuple(round(top[k] + (bottom[k] - top[k]) * t) for k in range(3)))
    logo = im.resize((s, s), Image.LANCZOS)
    # the book reaches nearer the sides than the top, and the frame's own glow lies along the top and the
    # bottom: so more is left out above and below than at the sides
    mask = Image.new('L', (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle((round(s * 0.065), round(s * 0.125), round(s * 0.935), round(s * 0.90)), radius=round(s * 0.14), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(s * 0.03))
    ground.paste(logo, (off, off), mask)
    return ground, bottom


def other_icon(src, framed=False):
    """An icon whose picture fills its square: the picture a little smaller, on a soft spread of itself."""
    im = Image.open(src).convert('RGB')
    ground = im.resize((N, N), Image.LANCZOS).filter(ImageFilter.GaussianBlur(N * 0.06))
    # only the picture's outer band is spread, so no part of its middle shows twice
    band = im.crop((0, 0, im.width, max(2, im.height // 14))).resize((N, N), Image.LANCZOS).filter(ImageFilter.GaussianBlur(N * 0.08))
    ground = Image.blend(ground, band, 0.65)
    s = round(N * (0.96 if framed else 0.80))
    pic = im.resize((s, s), Image.LANCZOS)
    mask = Image.new('L', (s, s), 0)
    inset = round(s * 0.05)
    ImageDraw.Draw(mask).rounded_rectangle((inset, inset, s - inset, s - inset), radius=round(s * 0.10), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(s * 0.03))
    ground.paste(pic, ((N - s) // 2, (N - s) // 2), mask)
    c = ground.resize((1, 1), Image.BOX).getpixel((0, 0))
    return ground, c


def write(name, pic, colour, colours):
    for dens, px in SIZES.items():
        d = RES / f'mipmap-{dens}'
        d.mkdir(parents=True, exist_ok=True)
        pic.resize((px, px), Image.LANCZOS).save(d / f'{name}_fg.webp', 'WEBP', quality=92, method=6)
    v26 = RES / 'mipmap-anydpi-v26'
    v26.mkdir(parents=True, exist_ok=True)
    (v26 / f'{name}.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        f'    <background android:drawable="@color/{name}_bg"/>\n    <foreground android:drawable="@mipmap/{name}_fg"/>\n</adaptive-icon>\n')
    colours.append(f'    <color name="{name}_bg">#{colour[0]:02X}{colour[1]:02X}{colour[2]:02X}</color>')


if __name__ == '__main__':
    colours = []
    pic, c = main_icon('assets/images/logo.png')
    write('ic_launcher', pic, c, colours)
    for f in sorted((RES / 'mipmap-xxxhdpi').glob('ic_launcher_*.png')):
        name = f.stem
        src = pathlib.Path('assets/images') / f'icon_{name[len("ic_launcher_"):]}.png'
        # the one with a frame of its own is laid larger, so its frame too stays outside what is shown
        pic, c = other_icon(src if src.exists() else f, framed=name.endswith('classic'))
        write(name, pic, c, colours)
    (RES / 'values').mkdir(parents=True, exist_ok=True)
    (RES / 'values' / 'ic_launcher_grounds.xml').write_text('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n' + '\n'.join(colours) + '\n</resources>\n')
    print('adaptive icons:', len(colours))
