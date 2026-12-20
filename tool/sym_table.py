#!/usr/bin/env python3
"""Writes tool/sym_names.txt: for every Apple-style glyph the app uses (cupertino_icons), the name of
the real Apple symbol drawn in its place on iPhone (tool/sym_atlas.swift renders them at build time).

  python3 tool/sym_table.py path/to/cupertino/icons.dart
"""
import glob, re, sys
CUP = open(sys.argv[1]).read()
allc = {k: int(v, 16) for k, v in re.findall(r'static const IconData (\w+) =\s*IconData\(\s*(0x[0-9a-f]+)', CUP)}
used_names = set(re.findall(r"// cup:(\w+)", open('lib/ui/sf.dart').read()))
for f in glob.glob('lib/**/*.dart', recursive=True):
    used_names |= set(re.findall(r'CupertinoIcons\.(\w+)', open(f).read()))
SPECIAL = dict(l.split('=', 1) for l in open('tool/sym_special.txt').read().split() if '=' in l)
def sf(n): return SPECIAL.get(n, n.replace('_', '.'))
rows = sorted({(allc[n], n) for n in used_names if n in allc})
out = ''.join(f'{cp:x}\t{sf(n)}\t{n}\n' for cp, n in rows)
# Material marks that have no open Apple-style glyph: on iPhone they too take the real symbol (key m<codepoint>)
if len(sys.argv) > 2:
    MAT = {k: int(v, 16) for k, v in re.findall(r'static const IconData (\w+) =\s*IconData\(\s*(0x[0-9a-f]+)', open(sys.argv[2]).read())}
    for l in open('tool/sym_material.txt').read().split():
        k, v = l.split('=', 1)
        if k in MAT: out += f'm{MAT[k]:x}\t{v}\t{k}\n'
open('tool/sym_names.txt', 'w').write(out)
print(len(rows), 'symbols')
