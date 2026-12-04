"""Fetches the adhan voices and keeps them in the library branch: the whole adhan for listening inside the app,
and its opening (under thirty seconds, the most a phone lets an alert sound) for the alert itself.
Run by .github/workflows/adhan.yml:  python3 tool/fetch_adhan.py <out dir>"""
import json, os, subprocess, sys, urllib.parse, urllib.request

ARCHIVE = 'https://archive.org/download/Nida2at_Al_Ma2adhin_up-by-muslem/'
GITHUB = 'https://raw.githubusercontent.com/abodehq/Athan-MP3/master/Sounds/'

# id, name as shown, where he calls, source file
VOICES = [
    ('wadi', 'وديع اليمني', '', ARCHIVE + '002-wadea-alyamne__up_by_muslem.mp3'),
    ('mulla', 'علي بن أحمد ملا', 'المسجد الحرام', ARCHIVE + '027-ali_mulla__up_by_muslem.mp3'),
    ('hadrawi', 'فاروق حضراوي', 'المسجد الحرام', ARCHIVE + '021-farok-hdrawe__up_by_muslem.mp3'),
    ('fida', 'نايف فيده', 'المسجد الحرام', ARCHIVE + '008-naif-fada__up_by_muslem.mp3'),
    ('abbas', 'ماجد العباس', 'المسجد الحرام', ARCHIVE + '012-maged-ebrahem__up_by_muslem.mp3'),
    ('afifi', 'حسين عفيفي', 'المسجد النبوي', ARCHIVE + '017-hosan-afefe__up_by_muslem.mp3'),
    ('kamal', 'عمر يوسف كمال', 'المسجد النبوي', ARCHIVE + '007-omar-yousf-kamal__up_by_muslem.mp3'),
    ('najdi', 'كامل نجدي', 'المسجد النبوي', ARCHIVE + '014-kamel-nagde__up_by_muslem.mp3'),
    ('afasy', 'مشاري راشد العفاسي', '', ARCHIVE + '009-mshare-rashed__up_by_muslem.mp3'),
    ('qatami', 'ناصر القطامي', '', GITHUB + urllib.parse.quote('Athan Nasser Alqatami.mp3')),
]

out = sys.argv[1]
os.makedirs(out + '/clip', exist_ok=True)


def ff(*a):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', *a], check=True)


def seconds(f):
    r = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', f], capture_output=True, text=True)
    return float(r.stdout.strip() or 0)


index = []
for vid, name, place, url in VOICES:
    src = f'/tmp/{vid}.src.mp3'
    try:
        req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(req, timeout=120) as r, open(src, 'wb') as f:
            f.write(r.read())
        n = seconds(src)
        if n < 60:
            raise Exception(f'too short ({n:.0f}s)')
        # the whole adhan, light enough to stream
        ff('-i', src, '-ac', '1', '-ar', '44100', '-b:a', '64k', f'{out}/{vid}.mp3')
        # its opening for the alert, fading out at the end
        # the alert begins with the voice at once: any quiet before it is cut
        fade = 'silenceremove=start_periods=1:start_threshold=-40dB,afade=t=out:st=27:d=2'
        ff('-i', src, '-t', '29', '-af', fade, '-ac', '1', '-ar', '44100', '-b:a', '64k', f'{out}/clip/{vid}.mp3')
        try:
            ff('-i', src, '-t', '29', '-af', fade, '-ac', '1', '-ar', '22050', '-c:a', 'adpcm_ima_qt', f'{out}/clip/{vid}.caf')
        except Exception:
            ff('-i', src, '-t', '29', '-af', fade, '-ac', '1', '-ar', '16000', '-c:a', 'pcm_s16le', f'{out}/clip/{vid}.caf')
        index.append({'id': vid, 'name': name, 'place': place, 'sec': round(n)})
        print('ok', vid, name, f'{n:.0f}s', os.path.getsize(f'{out}/clip/{vid}.caf') // 1024, 'KB caf')
    except Exception as e:
        print('MISSING', vid, name, e)

json.dump(index, open(out + '/index.json', 'w', encoding='utf-8'), ensure_ascii=False)
print(len(index), 'of', len(VOICES))
