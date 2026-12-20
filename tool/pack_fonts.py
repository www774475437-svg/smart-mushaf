"""Packs the 604 mushaf page fonts for the app: each p<N>.ttf is stored as p<N>.ttf.gz (the same
font, byte for byte once opened, in about two thirds of the space). Only the packed files go into
the app; the plain fonts stay in assets/qcf for the build cache. A page whose font could not be
packed keeps its plain font in the app, so nothing goes missing. Safe to run more than once: a
packed file is made again whenever its font is newer (after tool/fix_fonts.py)."""
import gzip
import os
import pathlib
import re

QCF = pathlib.Path('assets/qcf')
inside = []
if QCF.is_dir():
    for n in range(1, 605):
        t = QCF / f'p{n}.ttf'
        z = QCF / f'p{n}.ttf.gz'
        if not t.exists():
            continue
        try:
            if not z.exists() or z.stat().st_mtime < t.stat().st_mtime:
                raw = t.read_bytes()
                packed = gzip.compress(raw, compresslevel=9, mtime=0)
                assert gzip.decompress(packed) == raw
                z.write_bytes(packed)
            inside.append(z.name)
        except Exception as e:  # noqa
            print('page font', n, 'kept plain:', e)
            inside.append(t.name)

pub = pathlib.Path('pubspec.yaml')
s = pub.read_text()
m = re.search(r'^(\s*)- assets/qcf/\s*$', s, flags=re.M)
if m and inside:
    ind = m.group(1)
    s = s.replace(m.group(0), '\n'.join(f'{ind}- assets/qcf/{f}' for f in inside), 1)
    pub.write_text(s)
plain = sum((QCF / f'p{n}.ttf').stat().st_size for n in range(1, 605) if (QCF / f'p{n}.ttf').exists()) if QCF.is_dir() else 0
packed = sum((QCF / f).stat().st_size for f in inside)
print('page fonts in the app:', len(inside), 'plain', plain, 'packed', packed)
