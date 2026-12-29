"""أيقونة التطبيق: علامة استفهام عربية قوسها هلال، ونقطتها نقطة القلم. مرسومة من الصفر بمنحنيات قليلة."""
import re, sys, cairosvg
from pathlib import Path
S = 1024
MARK = 'M756 388 C756 230 648 118 504 118 C348 118 236 232 236 382 C236 514 312 580 392 632 C448 668 470 696 470 750 L578 750 C578 652 540 600 478 548 C424 502 392 456 392 390 C392 296 460 226 556 226 C660 226 738 294 756 388 Z'
DOT = 'M524 808 L602 886 L524 964 L446 886 Z'
def tr(p, k, dx, dy):
    n = [0]
    def f(m):
        v = float(m.group()); i = n[0]; n[0] += 1
        return f'{(v - (S/2 if i % 2 == 0 else 537)) * k + S/2 + (dx if i % 2 == 0 else dy):.1f}'
    return re.sub(r'-?\d+(?:\.\d+)?', f, p)
def svg(bg, fg, dot, k=.82, dx=6, dy=0, round_=0):
    B = f'<rect width="{S}" height="{S}" rx="{round_}" fill="{bg}"/>' if bg else ''
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {S} {S}">{B}<path d="{tr(MARK,k,dx,dy)}" fill="{fg}" stroke="{fg}" stroke-width="{16*k:.0f}" stroke-linejoin="round"/>'
            f'<path d="{tr(DOT,k,dx,dy)}" fill="{dot}" stroke="{dot}" stroke-width="{26*k:.0f}" stroke-linejoin="round"/></svg>')
if __name__ == '__main__':
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    PET, WH, CL = '#0f4c5c', '#ffffff', '#f0a868'
    png = lambda s, n, w: cairosvg.svg2png(bytestring=s.encode(), write_to=str(out / n), output_width=w, output_height=w)
    main = svg(PET, WH, CL)
    for w in (1024, 512, 192, 180): png(main, f'icon-{w}.png', w)
    png(svg(PET, WH, CL, .86, round_=220), 'icon-64.png', 64)
    png(svg('', WH, CL, .50), 'icon-fg.png', 1024)
    (out / 'mark.svg').write_text(svg(PET, WH, CL, .80, round_=250))
    (out / 'glyph.svg').write_text(svg('', PET, '#b4552d', 1))
