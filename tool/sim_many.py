"""The app's listening pipeline on single ayahs by hundreds of reciters.

FaisaI/tadabur (CC BY-NC 4.0): 600+ reciters, one ayah a row, shuffled. Used here only to
measure; nothing of it is trained on or kept in the app. Writes the same kind of file as
sim_asr.py, one case per ayah.  argv: model, out file, shard numbers…
"""
import io, json, os, re, sys
import numpy as np, librosa
import pyarrow.parquet as pq
from huggingface_hub import hf_hub_download

OUT = sys.argv[2]
SHARDS = [int(x) for x in sys.argv[3:]]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sim_asr  # loads the model named in argv[1]


def tidy(t):
    return re.sub(r'\s+', ' ', re.sub('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]', '', t)).strip()


cases, n, who = [], 0, set()
for k in SHARDS:
    p = hf_hub_download('FaisaI/tadabur', f'data/train-{k:05d}.parquet', repo_type='dataset', local_dir='many')
    f = pq.ParquetFile(p)
    for b in f.iter_batches(batch_size=20, columns=['audio', 'reciter_id', 'surah_id', 'ayah_id', 'text_ar_simple', 'ayah_duration_s']):
        for r in b.to_pylist():
            if not (1.5 <= (r['ayah_duration_s'] or 0) <= 45):
                continue
            ws = tidy(r['text_ar_simple'] or '').split(' ')
            if len(ws) < 2:
                continue
            try:
                a = librosa.load(io.BytesIO(r['audio']['bytes']), sr=16000)[0].astype(np.float32)
            except Exception as e:
                print('skip', e)
                continue
            n += 1
            who.add(r['reciter_id'])
            ev = sim_asr.simulate(a)
            heard = ' '.join(e[2] for e in ev if e[1] == 'f')
            if n % 25 == 1:
                print(n, 'reciter', r['reciter_id'], r['surah_id'] + 1, r['ayah_id'], round(len(a) / 16000, 1), '|', ' '.join(ws), '|', heard, flush=True)
            cases.append({'name': f'{n} r{r["reciter_id"]} {r["surah_id"] + 1}:{r["ayah_id"]}', 'words': [{'g': 0, 't': w} for w in ws],
                          'clean': {'0': ' '.join(ws)}, 'ends': {'0': round(len(a) / 16000, 2)}, 'events': ev})
    os.remove(p)
print('MANY clips', n, 'reciters', len(who))
print('WHO', ' '.join(str(x) for x in sorted(who)))
json.dump({'model': sys.argv[1], 'cases': cases}, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False)
