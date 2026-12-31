#!/usr/bin/env python3
"""توقيت آيات كل القرّاء داخل التطبيق: ملف صغير لكل قارئ في assets/timing، وقائمة السور لمن لم يكمل المصحف.

python3 tool/pack_timing.py <raw dir: {read}_{surah}.json = [[ayah,startMs,endMs]..]> <reads.json> <reciters.json>
الأرقام بأجزاء المئة من الثانية، بطول متغير. لكل سورة: العدد (0 = لا توقيت)، ثم الطريقة:
 1: الآيات متتابعة وكل آية تبدأ حيث انتهت التي قبلها: رقم الأولى، بدايتها، ثم أطوال الآيات.
 0: ثلاثة فروق موقّعة لكل آية: رقمها، وبدايتها عن نهاية ما قبلها، وطولها.
"""
import json, os, sys
raw, reads, rec = sys.argv[1:4]
root = os.path.join(os.path.dirname(__file__), '..')
out = os.path.join(root, 'assets', 'timing'); os.makedirs(out, exist_ok=True)
WOMEN = ('rodziah-abdulrahman', 'rogayah-sulong', 'sapinah-mamat')

def v(b, n):
    assert n >= 0
    while n > 127: b.append(n & 127 | 128); n >>= 7
    b.append(n)
def z(b, n): v(b, n * 2 if n >= 0 else -n * 2 - 1)

def pack(surahs):
    b = bytearray(b'AT1')
    for t in surahs:
        t = [(a, round(s / 10), round(e / 10)) for a, s, e in t]
        v(b, len(t))
        if not t: continue
        flat = all(t[i][0] == t[i-1][0] + 1 and t[i][1] == t[i-1][2] for i in range(1, len(t))) and all(e >= s >= 0 for _, s, e in t)
        b.append(1 if flat else 0)
        if flat:
            v(b, t[0][0]); v(b, t[0][1])
            for _, s, e in t: v(b, e - s)
        else:
            pa = pe = 0
            for a, s, e in t: z(b, a - pa); z(b, s - pe); z(b, e - s); pa, pe = a, e
    return bytes(b)

have = {}
for r in json.load(open(rec, encoding='utf-8'))['reciters']:
    for m in r['moshaf']: have[m['id']] = [int(x) for x in m['surah_list'].split(',') if x.strip()]
EXTRA = [90001]  # الشيخ يحيى الحجوري، من توقيت كروما
L = [r for r in json.load(open(reads, encoding='utf-8')) if not any(w in r['folder_url'] for w in WOMEN)]
total = modes = 0
for r in L:
    s = [json.load(open(f"{raw}/{r['id']}_{n}.json")) for n in range(1, 115)]
    b = pack(s); total += len(b)
    open(f"{out}/{r['id']}.bin", 'wb').write(b)
for i in EXTRA:
    b = pack([json.load(open(f'{raw}/{i}_{n}.json')) for n in range(1, 115)]); total += len(b)
    open(f'{out}/{i}.bin', 'wb').write(b)
part = {r['id']: have[r['id']] for r in L if len(have[r['id']]) < 114}
with open(os.path.join(root, 'lib', 'data', 'reciter_surahs.dart'), 'w', encoding='utf-8') as f:
    f.write('// Written by tool/pack_timing.py: the surahs of the reciters who have not recorded the whole Quran.\n// MP3Quran\'s reading number -> the surahs it has.\nconst Map<int, List<int>> kPartSurahs = {\n')
    for k in sorted(part): f.write(f'  {k}: {part[k]},\n')
    f.write('};\n\n// The readings whose ayah times come inside the app (assets/timing/<number>.bin).\nconst Set<int> kTimedInside = {' + ', '.join(str(r['id']) for r in sorted(L, key=lambda r: r['id'])) + ', ' + ', '.join(map(str, EXTRA)) + '};\n')
print(len(L), 'reciters', round(total / 1e6, 2), 'MB', len(part), 'partial')
