# -*- coding: utf-8 -*-
"""The teacher's voice of «وضع الأطفال», made once here and kept with the app.

  make.py <clips.json> <work folder>

Every recording of the list (peek_kidclips_test.dart writes it) is read by an open voice model (Supertonic 3, whose
licence leaves what it makes to whoever makes it), several times over, and a second model that writes down the sounds
of Arabic letter by letter (obadx/muaalem-model-v3_1, MIT) hears each reading and says how near it is to what was
meant. The best reading is kept, and what never came out right is told, not hidden."""
import sys,re,json,os,time,random
import numpy as np,soundfile as sf
sys.path.insert(0,'/home/claude/tts')
from lab import batch_lp,sc,J,IX
import stb
CL=json.load(open(sys.argv[1],encoding='utf-8')); W=sys.argv[2]; os.makedirs(W+'/wav',exist_ok=True); SR=44100
VOICE='M1'
FA,DA,KA,FN,DN,KN,SH,SK='\u064e\u064f\u0650\u064b\u064c\u064d\u0651\u0652'
LET='ءابتثجحخدذرزسشصضطظعغفقكلمنهوي'; SUN='تثدذرزسشصضطظلن'; Q='قطبجد'; V={FA:'ا',DA:'ۥ',KA:'ۦ'}
def g2p(t,stop=False):
    """The sounds of a fully vowelled text, in the judge's letters. With [stop] a word before a pause is read as one stops on it."""
    t=t.replace('ﷺ','صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ')
    t=t.replace('اللَّهِ','اللَّاهِ').replace('اللَّهَ','اللَّاهَ').replace('اللَّهُ','اللَّاهُ').replace('لِلَّهِ','لِلَّاهِ').replace('هَذَا','هَاذَا').replace('هَذِهِ','هَاذِهِ').replace('هَكَذَا','هَاكَذَا').replace('آ','ء'+FA+'ا')
    out=''; ph=[p for p in re.split('[،.؛؟!:]+',t) if p.strip()]
    for p in ph:
        ws=p.split(); r=''
        for wi,w in enumerate(ws):
            last=wi==len(ws)-1; first=wi==0
            m=re.match('^(ب'+KA+'|و'+FA+'|ف'+FA+'|ك'+FA+')?ا(ل)'+SK+'?(.)('+SH+'?)',w)
            pre=''
            if m:
                pre=m.group(1) or ''; body=w[m.end(2):].lstrip(SK)
                if body[:1] in SUN or body[:2]==('ل'+SH): head=''; 
                else: head='ل'
                start=(pre if pre else (('ء'+FA) if first else ''))
                w=start+head+body
                if body[:1] in SUN and SH not in body[:3]: w=start+body[0]+SH+body[1:]
            elif w[0]=='ا': w=(('ء'+(DA if re.match('ا..?'+SK+'?.'+DA,w) else KA)) if first else '')+re.sub('^ا['+FA+DA+KA+']?','',w)
            u=[(x[0],x[1:]) for x in re.findall('[\u0621-\u064a][\u064b-\u0652]*',w)]; o=''
            for k,(c,mk) in enumerate(u):
                end=k==len(u)-1; stopnow=last and end
                c={'أ':'ء','إ':'ء','ؤ':'ء','ئ':'ء'}.get(c,c)
                if c=='ى' or (c=='ا' and not mk):
                    if o and o[-1]==FA: o+='اا'
                    elif not o and r: pass
                    continue
                if c=='ة':
                    if stop and stopnow: o+='ه'; continue
                    c='ت'
                if c=='و' and not mk and o and o[-1]==DA: o+='ۥۥ'; continue
                if c=='ي' and not mk and o and o[-1]==KA: o+='ۦۦ'; continue
                if SH in mk: o+=c
                o+=c
                for h,n in((FA,''),(DA,''),(KA,''),(FN,'ن'),(DN,'ن'),(KN,'ن')):
                    if h in mk:
                        if stop and stopnow and h!=FN: break
                        if stop and stopnow and h==FN: o+=FA+'اا'; break
                        o+={FN:FA,DN:DA,KN:KA}.get(h,h)+n
                        break
                else:
                    if c in Q: o+='ڇ'
                if stop and stopnow and c in Q and o[-1]==c: o+='ڇ'
            r+=o
        out+=r
    return out
def fold(h):
    for a in 'اۥۦ': h=re.sub(a+'+',a,h)
    return h.replace('ڇ','').replace('ں','ن').replace('۾','م')
def dist(a,b):
    d=list(range(len(b)+1))
    for i,x in enumerate(a,1):
        p,d[0]=d[0],i
        for j,y in enumerate(b,1): p,d[j]=d[j],min(d[j]+1,d[j-1]+1,p+(x!=y))
    return d[-1]
C28=list('ءبتثجحخدذرزسشصضطظعغفقكلمنهوي')
AR='ابتثجحخدذرزسشصضطظعغفقكلمنهوي'
from cast import L as NAMES
def rivals(k):
    """What a single letter or sound could be taken for: every other letter, and the same with another vowel."""
    if re.match('n\\d',k): return [x[2] for x in NAMES],int(k[1:])
    m=re.match('s(\\d)_(\\d\\d)_(\\d)$',k)
    if not m: return None
    s,l,f=int(m[1]),int(m[2]),int(m[3]); v=FA+DA+KA
    def one(c,h):
        if s<3: return c+h+V[h]*2
        if s==6: return c+h+V[h]*2
        if s==4: return 'ء'+h+c+('ڇ' if c in Q else '')
        if s==5: return c+h+'ن'
        return 'ءَ'+c+c+h
    hs=[v[s]] if s<3 else [v[f]]
    a=[one(c,h) for c in C28 for h in v]; h=hs[0]
    return a,l*3+v.index(h)
def texts(k,t):
    """The ways a recording is asked for: a letter alone is hard to say well, so it is asked for long and shortened after."""
    m=re.match('s(\\d)_(\\d\\d)_(\\d)$',k)
    if re.match('n\\d',k): b=t.rstrip(SK)+SK; return [b,b+'.',b+'!','2 '+b,b+'،']
    if m:
        s,l,f=int(m[1]),int(m[2]),int(m[3]); c=AR[l]; h=(FA+DA+KA)[s if s<3 else f]
        a=('إ' if h==KA else 'أ') if c=='ا' else c; lg='آ' if (c=='ا' and h==FA) else a+h+{FA:'ا',DA:'و',KA:'ي'}[h]
        # a damma alone at the head of a word is said badly; after «قُلْ» it comes out as it should
        if s in(0,1,2,6): return ['3 '+lg,'3 '+lg,lg,'3 '+lg,'2 '+lg] if h==DA else [lg,'3 '+lg,lg+'!','2 '+lg,'3 '+lg]
        if s==5: return [a+h+'نْ',t,'3 '+a+h+'نْ',a+h+'نْ.','2 '+a+h+'نْ']
        if s==4: return [t,'3 '+t,'أُو'+t[2:],t+'!','2 أُو'+t[2:]] if h==DA else [t,'3 '+t,t+'!','2 '+t,'3 '+t]
        return [t,'3 '+t,t+'!','2 '+t,'3 '+t]
    b=t.strip()
    return [b,b+'.' if b[-1] not in '.!؟' else b,b,b+'،' if b[-1] not in '.!؟' else b]
def trim(w,db=38,lead=.03,tail=.09):
    f=np.array([np.sqrt((w[i:i+441]**2).mean()+1e-12) for i in range(0,max(1,len(w)-441),441)]); on=np.where(f>f.max()*10**(-db/20))[0]
    if len(on)==0: return w
    a=max(0,on[0]*441-int(lead*SR)); b=min(len(w),(on[-1]+1)*441+int(tail*SR)); w=w[a:b].copy(); n=int(.012*SR); w[:n]*=np.linspace(0,1,n); m=int(.05*SR); w[-m:]*=np.linspace(1,0,m); return w
def short(w,h):
    """A long vowel made short: the letter whole, then a little of the vowel, dying away."""
    w=trim(w); e=np.array([np.sqrt((w[i:i+441]**2).mean()+1e-12) for i in range(0,len(w)-441,441)]); pk=e.max()
    st=int(np.argmax(e>pk*.5)); n=min(len(w),(st+20)*441); w=w[:n].copy(); m=int(.075*SR); w[-m:]*=np.cos(np.linspace(0,np.pi/2,m))**1.5; return np.concatenate([w,np.zeros(int(.05*SR),'float32')])
def after(w):
    """What came after «قُلْ»: from the end of the longest silence."""
    e=np.array([np.sqrt((w[i:i+441]**2).mean()+1e-12) for i in range(0,len(w)-441,441)]); q=e<e.max()*.05; best_=(0,0); n=0
    for i in range(int(len(e)*.12),int(len(e)*.8)):
        n=n+1 if q[i] else 0
        if n>best_[0]: best_=(n,i)
    return [w[best_[1]*441:]] if best_[0]>=5 else []
def halves(w):
    """What was said twice, as two readings: cut in the middle of the long silence between them."""
    e=np.array([np.sqrt((w[i:i+441]**2).mean()+1e-12) for i in range(0,len(w)-441,441)]); q=e<e.max()*.03; a,b=int(len(e)*.25),int(len(e)*.75); best_=(0,len(e)//2); n=0
    for i in range(a,b):
        n=n+1 if q[i] else 0
        if n>best_[0]: best_=(n,i-n//2)
    c=best_[1]*441; return [w[:c],w[c:]] if best_[0]>=6 else [w]
def level(w):
    r=np.sqrt((w[np.abs(w)>np.abs(w).max()*.05]**2).mean()+1e-12); w=w*(0.12/r); p=np.abs(w).max(); return w*(.95/p) if p>.95 else w
best=json.load(open(W+'/best.json')) if os.path.exists(W+'/best.json') else {}
def grade(k,t,lp):
    """(good, score, heard): for a sound, how far it stands above its rivals; for words, how few sounds differ."""
    R=rivals(k); h=J.text(lp)
    if R:
        a,i=R; s=sc(lp,a); x=float(s[i]); s2=s.clone()
        for j,q in enumerate(a):
            if q==a[i]: s2[j]=-1e9
        m=x-float(s2.max())
        if re.search('ق['+FA+DA+']?ل',h): return False,-99.,h  # the word before it was not cut away
        # «أُسْ» begins with a rounded vowel and hardly any hamza, which is written down as a waw
        if m<=0 and re.match('s4_\\d\\d_1',k) and re.match('^و['+FA+DA+']?'+C28[int(k[3:5])]+'[ڇ]?$',h): m=.01
        return m>0,m,h
    # the last hamza of a letter's name is hardly heard when one stops on it
    end=lambda x:re.sub('([ءع]['+FA+DA+KA+']?|(?<='+FA+')[هت])$','',re.sub('([^'+FA+DA+KA+'])\\1','\\1',fold(x)))
    e=[g2p(t),g2p(t,True)]; d=min(dist(end(h),end(x))/max(4,len(end(x))) for x in e)
    lk=max(float(s)/len(x) for s,x in zip(sc(lp,e),e)); return d<=.17,-d*10+lk*.5,h
if __name__=='__main__':
    keys=sorted(CL,key=lambda k:(not k.startswith('c_'),re.match('[a-z_]+',k)[0]!='n',k))
    only=os.environ.get('ONLY'); keys=[k for k in keys if not only or re.match(only,k)]
    keys=[k for k in keys if not re.match('s[012]_',k)]
    R=int(os.environ.get('ROUNDS','8')); t0=time.time()
    def keep(): json.dump(best,open(W+'/best.tmp','w'),ensure_ascii=False,indent=0); os.replace(W+'/best.tmp',W+'/best.json')
    # readings made before and not yet judged (the work was cut short)
    old=[k for k in keys if k not in best and os.path.exists(f'{W}/wav/{k}.wav')]
    for i in range(0,len(old),12):
        ks=old[i:i+12]; ws=[sf.read(f'{W}/wav/{k}.wav',dtype='float32')[0] for k in ks]
        for k,w,lp in zip(ks,ws,batch_lp(ws)):
            g,x,h=grade(k,CL[k],lp); best[k]={'good':bool(g),'score':round(x,3),'heard':h,'want':g2p(CL[k]),'sec':round(len(w)/SR,2),'r':0}
    keep(); print('judged again',len(old),round(time.time()-t0),flush=True)
    for r in range(R):
        if r<best.get('_round',{'n':0})['n']: continue
        best['_round']={'n':r}
        todo=[k for k in keys if not(k in best and best[k]['good'] and (best[k]['score']>(3 if rivals(k) else -.35) or r>=3) or (k in best and best[k].get('seen',-1)>=r))]
        print('ROUND',r,'left',len(todo),round(time.time()-t0),flush=True)
        todo.sort(key=lambda k:len(CL[k]))
        for i in range(0,len(todo),12):
            ks=todo[i:i+12]; tx=[texts(k,CL[k]) for k in ks]; tx=[x[r%len(x)] for x in tx]; tw=[x[0] if x[:2] in('2 ','3 ') else '' for x in tx]; ws=stb.say([x[2:]+'، '+x[2:]+'.' if t2=='2' else 'قُلْ، '+x[2:]+'.' if t2=='3' else x for x,t2 in zip(tx,tw)],VOICE,steps=8,speed=[.95,.9,1.0,.85,.95,.9,.8,1.05][r%8],seed=100+r*997+i)
            kw=[(k,trim(h)) for k,w,t2 in zip(ks,ws,tw) for h in (halves(w) if t2=='2' else after(w) if t2=='3' else [w]) if len(h)>SR*.15]; ks=[a for a,_ in kw]; ws=[b for _,b in kw]
            if not ws: continue
            for k,w,lp in zip(ks,ws,batch_lp(ws)):
                g,s,h=grade(k,CL[k],lp); best.get(k,{})['seen']=r
                if k not in best or (g,s)>(best[k]['good'],best[k]['score']):
                    best[k]={'good':bool(g),'score':round(s,3),'heard':h,'want':g2p(CL[k]),'sec':round(len(w)/SR,2),'r':r,'seen':r}; sf.write(f'{W}/wav/{k}.wav',level(w),SR)
            keep()
    # the short vowels are cut from the long ones: the same letter in the same voice, only shorter (a vowel alone and
    # short is too little for the second model to judge, so the long one it was cut from is what was judged)
    for l in range(28):
        for f in range(3):
            a,b=f's6_{l:02}_{f}',f's{f}_{l:02}_0'
            if a not in best: continue
            w,_=sf.read(f'{W}/wav/{a}.wav',dtype='float32'); w=short(w,0); sf.write(f'{W}/wav/{b}.wav',level(w),SR); best[b]=dict(best[a],sec=round(len(w)/SR,2),cut=a)
    keep()
    keys=[k for k in CL if k in best]; bad=[k for k in keys if not best[k]['good']]
    print('DONE',len(keys),'not right',len(bad),round(time.time()-t0),[(k,CL[k],best[k]['heard']) for k in bad][:80])
