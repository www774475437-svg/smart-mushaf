"""Only «التفسير الميسر» goes inside the app (asked 2027-01-01, to make the app smaller by about 30 MB).

`out`  (before the build): the other tafsirs are moved out of assets/data, and tafsirs.json names what stays.
`back` (after the build):  they are put back, so the build cache keeps them all and no source is asked twice.

In the app a tafsir that is not inside is read from the net, and brought whole to the phone the first time its reader
opens it or when he presses its download (TafsirService.bring / download).
"""
import glob
import json
import os
import shutil
import sys

KEEP = {'muyassar'}
ORDER = ['muyassar', 'jalalayn', 'saadi', 'ibnkathir', 'tabari', 'baghawi', 'qurtubi', 'waseet']
DATA = 'assets/data'
HELD = os.path.join(os.environ.get('RUNNER_TEMP') or '/tmp', 'tafsir-held')


def here():
    got = {os.path.basename(p)[len('tafsir_'):-len('.json.gz')] for p in glob.glob(os.path.join(DATA, 'tafsir_*.json.gz'))}
    return [t for t in ORDER if t in got] + sorted(got - set(ORDER))


mode = sys.argv[1] if len(sys.argv) > 1 else 'out'
if mode == 'out':
    os.makedirs(HELD, exist_ok=True)
    for t in here():
        if t not in KEEP:
            shutil.move(os.path.join(DATA, 'tafsir_%s.json.gz' % t), os.path.join(HELD, 'tafsir_%s.json.gz' % t))
    if not KEEP <= set(here()):
        sys.exit('slim_tafsirs: the tafsir that must stay inside the app is missing: %s' % sorted(KEEP - set(here())))
elif mode == 'back':
    for p in glob.glob(os.path.join(HELD, 'tafsir_*.json.gz')):
        shutil.move(p, os.path.join(DATA, os.path.basename(p)))
else:
    sys.exit('slim_tafsirs: out or back')
with open(os.path.join(DATA, 'tafsirs.json'), 'w', encoding='utf-8') as f:
    json.dump(here(), f, ensure_ascii=False, separators=(',', ':'))
print('tafsirs inside the app:', here(), '| held outside:', sorted(os.path.basename(p) for p in glob.glob(os.path.join(HELD, '*'))))
