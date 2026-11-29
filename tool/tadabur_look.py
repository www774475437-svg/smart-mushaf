"""A first look at FaisaI/tadabur (CC BY-NC 4.0, for measuring only): how it is laid out."""
import sys, json, collections
import pyarrow.parquet as pq
from huggingface_hub import hf_hub_download, HfApi
api = HfApi()
info = api.dataset_info('FaisaI/tadabur', files_metadata=True)
sizes = {s.rfilename: s.size for s in info.siblings}
tot = sum(v or 0 for v in sizes.values())
print('files', len(sizes), 'total GB', round(tot / 1e9, 1))
for n in ('sheikh_dict.json', 'surah_dict.json'):
    p = hf_hub_download('FaisaI/tadabur', n, repo_type='dataset')
    d = json.load(open(p, encoding='utf-8-sig'))
    print(n, type(d).__name__, len(d), str(list(d.items())[:3] if isinstance(d, dict) else d[:3])[:400])
for k in [int(x) for x in sys.argv[1:]]:
    n = f'data/train-{k:05d}.parquet'
    print('==', n, round((sizes.get(n) or 0) / 1e6), 'MB')
    p = hf_hub_download('FaisaI/tadabur', n, repo_type='dataset')
    f = pq.ParquetFile(p)
    print(f.schema_arrow)
    cols = [c for c in f.schema_arrow.names if 'audio' not in c.lower() or 'filename' in c.lower()]
    t = f.read(columns=cols).to_pylist()
    print('rows', len(t))
    print({k: (str(v)[:200]) for k, v in t[0].items()})
    rec = collections.Counter(r.get('reciter_id') for r in t)
    sur = collections.Counter(r.get('surah_id') for r in t)
    print('reciters', len(rec), rec.most_common(8))
    print('surahs', sorted(sur.items())[:20], '…', len(sur))
    print('first rows', [(r.get('reciter_id'), r.get('surah_id'), r.get('ayah_id')) for r in t[:12]])
    print('last rows', [(r.get('reciter_id'), r.get('surah_id'), r.get('ayah_id')) for r in t[-6:]])
    b = f.read_row_group(0, columns=[c for c in f.schema_arrow.names if c not in cols][:1]).to_pylist()[0]
    for kk, v in b.items():
        print('audio col', kk, type(v).__name__, (list(v.keys()) if isinstance(v, dict) else ''), (v.get('path') if isinstance(v, dict) else ''), len(v.get('bytes') or b'') if isinstance(v, dict) else '')
        if isinstance(v, dict) and v.get('bytes'): print('magic', v['bytes'][:12])
