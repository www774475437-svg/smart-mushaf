"""Keeps the big tafsirs out of the app: «التفسير الميسر» and «السعدي» (1.5 MB, which «اسأل تبيان» and «تفسير اليوم»
lean on; added 2027-01-01 by his word) stay inside, the rest are read
from the library branch the first time each is opened (see tafsirs.yml). The files themselves stay
in assets/data so the build cache keeps them; they are only left out of what Flutter packs."""
import json
import pathlib
import re

KEEP = {'muyassar', 'saadi'}
data = pathlib.Path('assets/data')
files = sorted(p.name for p in data.iterdir() if p.is_file())
inside = [f for f in files if not (f.startswith('tafsir_') and f.endswith('.json.gz') and f[7:-8] not in KEEP)]
(data / 'tafsirs.json').write_text(json.dumps(sorted(KEEP)))
pub = pathlib.Path('pubspec.yaml')
s = pub.read_text()
m = re.search(r'^(\s*)- assets/data/\s*$', s, flags=re.M)
if m:
    ind = m.group(1)
    s = s.replace(m.group(0), '\n'.join(f'{ind}- assets/data/{f}' for f in inside), 1)
    pub.write_text(s)
print('inside the app:', len(inside), 'files of', len(files))
