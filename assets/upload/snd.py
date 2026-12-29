import numpy as np,subprocess
S=44100;rg=np.random.default_rng(4)
def t(d):return np.arange(int(S*d))/S
def env(n,a=.01,r=.1):
    e=np.ones(n);A=int(S*a);Rr=int(S*r);e[:A]=np.linspace(0,1,A);e[-Rr:]*=np.linspace(1,0,Rr);return e
def lp(x,f):
    X=np.fft.rfft(x);q=np.fft.rfftfreq(len(x),1/S);return np.fft.irfft(X/(1+(q/f)**4),len(x))
def hp(x,f):
    X=np.fft.rfft(x);q=np.fft.rfftfreq(len(x),1/S);return np.fft.irfft(X*(q/f)**4/(1+(q/f)**4),len(x))
def horn(freq,n,bright=12):
    ph=2*np.pi*np.cumsum(freq*np.ones(n))/S;return sum(np.sin(k*ph)/k**.8*np.exp(-k/bright) for k in range(1,26))
def put(o,x,at):
    i=int(at*S);x=x[:max(0,len(o)-i)];o[i:i+len(x)]+=x
def room(x,w=.25):
    o=np.concatenate([x,np.zeros(int(S*.5))]);ir=rg.normal(size=int(S*.5))*np.exp(-t(.5)*9);n=len(o)+len(ir)
    y=np.fft.irfft(np.fft.rfft(o,n)*np.fft.rfft(ir,n),n)[:len(o)];return o+w*y/np.abs(y).max()*np.abs(o).max()
def drum(f,d=.35,dec=12,noise=.15):
    x=t(d);return np.sin(2*np.pi*(f*x+f*.9/18*(1-np.exp(-18*x))))*np.exp(-dec*x)+noise*rg.normal(size=len(x))*np.exp(-45*x)
def snare(d=.18,g=1):
    x=t(d);return g*(hp(rg.normal(size=len(x)),1200)*np.exp(-24*x)*.7+np.sin(2*np.pi*190*x)*np.exp(-30*x)*.6)
def crash(d=2):
    x=t(d);return hp(rg.normal(size=len(x)),3500)*np.exp(-2.6*x)*.8
def vuvu():
    d=3.2;o=np.zeros(int(S*d))
    for f,a,l,g in((233,0,3.1,1),(229,.25,2.6,.7),(237,.5,2.5,.7)):
        n=int(S*l);x=t(l)[:n];put(o,g*lp(horn(f*(1+.006*np.sin(2*np.pi*5*x)+.05*np.exp(-x*14)*-1),n,14)*env(n,.06,.35)*(1+.12*np.sin(2*np.pi*27*x)),2600),a)
    return room(o,.2)
def womp():
    o=np.zeros(int(S*3.1))
    for f,a,l in((311,0,.42),(293.7,.45,.42),(277.2,.9,.42),(261.6,1.35,1.6)):
        n=int(S*l);x=np.arange(n)/S;v=(.035 if l>1 else .008)*np.sin(2*np.pi*5.5*x)*np.minimum(1,x*3);fr=f*(1+v)*(1-.06*np.clip(x-1,0,1)if l>1 else 1)
        y=horn(fr,n,7)*env(n,.03,.12);w=.5+.5*np.minimum(1,x*9);put(o,lp(y,1800)*w,a)
    return room(o,.2)
def roll():
    o=np.zeros(int(S*4));a=0;k=0
    while a<2.3:put(o,snare(.12,(.25+.75*a/2.3)*(.9+.2*rg.random())),a);a+=.045;k+=1
    put(o,drum(75,.7,6,.3)*1.6,2.4);put(o,crash(1.6)*1.3,2.4);return room(o,.12)
def samba():
    b=60/132;o=np.zeros(int(S*(b*8+.6)));s=b/4
    for bar in range(2):
        for i in range(16):
            at=(bar*16+i)*s
            put(o,snare(.09,.55 if i%4 in(0,3) else .22),at)
            if i%8==4:put(o,drum(62,.5,6)*1.5,at)
            if i%8==0:put(o,drum(82,.3,12)*.9,at)
            if i in(0,3,6,10,12):
                x=t(.12);f=880 if i in(0,6,12) else 1320;put(o,(np.sin(2*np.pi*f*x)+.6*np.sin(2*np.pi*f*1.48*x))*np.exp(-32*x)*.5,at)
    n=int(S*.5);x=t(.5);wh=np.sin(2*np.pi*np.cumsum(2500+180*np.sign(np.sin(2*np.pi*28*x)))/S)*env(n,.01,.06)*.45
    put(o,wh,b*7);return room(o,.12)
def siren():
    n=int(S*3.4);x=t(3.4)[:n];y=horn(155*(1+.003*np.sin(2*np.pi*6*x)),n,18)+.8*horn(196,n,18)+.6*horn(233,n,16);return room(lp(y,3200)*env(n,.05,.5),.35)
def boing():
    n=int(S*1.3);x=t(1.3)[:n];f=170+150*np.exp(-2*x)*np.sin(2*np.pi*(9*x+2.5*x*x))+90*np.exp(-4*x);y=horn(f,n,3)*np.exp(-3*x)*env(n,.004,.1);return room(y,.1)
for nm,f in(("Vuvuzela",vuvu),("Sad Trombone",womp),("Drum Roll",roll),("Samba Drums",samba),("Goal Siren",siren),("Boing",boing)):
    y=f();y=np.tanh(1.3*y/np.abs(y).max());y=y/np.abs(y).max()*.8
    subprocess.run(['ffmpeg','-y','-loglevel','error','-f','f32le','-ar',str(S),'-ac','1','-i','-','-c:a','libvorbis','-q:a','6',f'sonidos/{nm}.ogg'],input=y.astype('f4').tobytes(),check=True)
    r=np.sqrt((y**2).mean());X=np.abs(np.fft.rfft(y));q=np.fft.rfftfreq(len(y),1/S);print(nm,round(len(y)/S,1),'s rms',round(r,2),'peak Hz',int(q[X.argmax()]))
