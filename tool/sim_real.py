"""The app's listening pipeline on ordinary people reciting into their phones.

RetaSy/quranic_audio_dataset: volunteers from non-Arab countries each reading one ayah, judged
by annotators as correct or not. Used here only to measure; nothing of it is kept in the app.
Writes the same kind of file as sim_asr.py, one case per recording.
"""
import glob, io, json, os, re, sys
import numpy as np, librosa
import pyarrow.parquet as pq
from huggingface_hub import snapshot_download

OUT = sys.argv[2]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sim_asr  # loads the model named in argv[1]

QURAN = {'Al-Asr', 'Al-Faatihah', 'Al-Falaq', 'Al-Humazah', 'Al-Ikhlas', 'Al-Kafiroon', 'Al-Kauthar', 'Al-Masad', 'An-Nas', 'An-Nasr', 'Ayat al-Kursi'}


def tidy(t):
    t = t.replace('ی', 'ي').replace('ک', 'ك')
    t = re.sub('[࣓-ࣿۖ-ۭـ]', '', t)
    return re.sub(r'\s+', ' ', t).strip()


snapshot_download('RetaSy/quranic_audio_dataset', repo_type='dataset', local_dir='real', allow_patterns=['*.parquet'])
cases, n = [], 0
for f in sorted(glob.glob('real/**/*.parquet', recursive=True)):
    for r in pq.read_table(f, columns=['audio', 'Surah', 'Aya', 'final_label', 'reciter_country']).to_pylist():
        if r['final_label'] not in ('correct', 'in_correct') or r['Surah'] not in QURAN or 'أَعُوذُ بِاللَّهِ' in r['Aya']:
            continue
        try:
            a = librosa.load(io.BytesIO(r['audio']['bytes']), sr=16000)[0].astype(np.float32)
        except Exception as e:
            print('skip', e)
            continue
        if len(a) < 8000:
            continue
        n += 1
        ws = tidy(r['Aya']).split(' ')
        ev = sim_asr.simulate(a)
        heard = ' '.join(e[2] for e in ev if e[1] == 'f')
        print(n, r['final_label'], r['reciter_country'], round(len(a) / 16000, 1), '|', ' '.join(ws), '|', heard, flush=True)
        cases.append({'name': f'{n} {r["Surah"]} {r["final_label"]}', 'words': [{'g': 0, 't': w} for w in ws],
                      'clean': {'0': ' '.join(ws)}, 'ends': {'0': round(len(a) / 16000, 2)}, 'events': ev,
                      'rms': float(np.sqrt(np.mean(a * a))), 'country': r['reciter_country']})
json.dump({'model': sys.argv[1], 'cases': cases}, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False)
