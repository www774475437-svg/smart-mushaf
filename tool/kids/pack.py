# -*- coding: utf-8 -*-
"""Puts the recordings into their parcels: pack.py <work folder> <clips.json> <out folder>

The first goes into the app (assets/kids/voice/p0.bin) with the table of sizes; the others go to the server, under
kids/v1/. Which parcel a recording goes in is the app's own rule (kidPackOf), kept the same here."""
import sys,json,os,re,struct,subprocess,concurrent.futures as F
W,C,O=sys.argv[1:4]; CL=json.load(open(C,encoding='utf-8')); ROOT=os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..')); os.makedirs(O,exist_ok=True); os.makedirs(W+'/mp3',exist_ok=True)
def pack(c):
    if c.startswith('c_'): return 0
    k=re.sub('[0-9_].*$','',c); n=int(re.search(r'\d+',c)[0])
    return {'s':{6:2,4:3,5:4,7:5}.get(n,1),'p':1,'w':1 if n<28 else 2+(n-28)//14,'l':6,'r':6,'d':1,'h':1,'ah':1}.get(k,0)
def enc(c):
    subprocess.run(['ffmpeg','-v','error','-y','-i',f'{W}/wav/{c}.wav','-ac','1','-ar','44100','-c:a','libmp3lame','-b:a','80k','-map_metadata','-1','-write_xing','0','-id3v2_version','0',f'{W}/mp3/{c}.mp3'],check=True)
have=[c for c in CL if os.path.exists(f'{W}/wav/{c}.wav')]
with F.ThreadPoolExecutor(2) as x: list(x.map(enc,have))
size={}
for k in range(7):
    t={}; b=b''
    for c in have:
        if pack(c)!=k: continue
        d=open(f'{W}/mp3/{c}.mp3','rb').read(); t[c]=[len(b),len(d)]; b+=d
    h=json.dumps(t,separators=(',',':')).encode(); d=struct.pack('>I',len(h))+h+b; size[f'p{k}']=len(d)
    open(os.path.join(ROOT,'assets/kids/voice/p0.bin') if k==0 else f'{O}/p{k}.bin','wb').write(d); print('p%d'%k,len(t),'recordings',round(len(d)/1e6,2),'MB')
json.dump({'size':size},open(os.path.join(ROOT,'assets/kids/voice/index.json'),'w')); print('all',round(sum(size.values())/1e6,2),'MB; missing',[c for c in CL if c not in have])
