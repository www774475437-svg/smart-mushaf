"""A first look at RetaSy/quranic_audio_dataset: ordinary people reciting into their phones."""
import collections, glob
import pyarrow.parquet as pq
from huggingface_hub import snapshot_download

d = snapshot_download('RetaSy/quranic_audio_dataset', repo_type='dataset', local_dir='real', allow_patterns=['*.parquet', '*.md'])
fs = sorted(glob.glob('real/**/*.parquet', recursive=True))
print(fs)
cols = ['Surah', 'Aya', 'duration_ms', 'golden', 'final_label', 'reciter_country', 'reciter_qiraah', 'judgments_num']
lab, pairs, dur = collections.Counter(), collections.Counter(), collections.Counter()
for f in fs:
    t = pq.read_table(f, columns=cols).to_pylist()
    print(f, len(t), pq.read_schema(f).names)
    for r in t:
        lab[r['final_label']] += 1
        if r['final_label'] in ('correct', 'in_correct'):
            pairs[(r['Surah'], r['Aya'], r['final_label'])] += 1
            dur[r['final_label']] += (r['duration_ms'] or 0) / 1000
print(lab)
print(dur)
for k, v in sorted(pairs.items(), key=lambda x: str(x)):
    print(v, k)
