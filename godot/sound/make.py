# Makes the demons' voices from scratch: a rough buzzing throat, a mouth that opens and closes, breath, and grit. Run from the game folder.
import numpy as np, wave
R=22050
def save(n,x,peak=.85):
    x=x/np.abs(x).max()*peak; f=int(.01*R); x[:f]*=np.linspace(0,1,f); x[-f*4:]*=np.linspace(1,0,f*4)
    w=wave.open(f"sound/{n}.wav","wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x*32767).astype("<i2").tobytes()); w.close()
def smooth(r,n,every): k=int(n/every)+3; return np.interp(np.arange(n)/every,np.arange(k),r.uniform(-1,1,k))
def res(x,f,bw):   # one resonance of the mouth, its pitch moving with time
    y=np.zeros_like(x); a=b=0.; r=np.exp(-np.pi*bw/R)
    c=2*r*np.cos(2*np.pi*f/R); r2=r*r
    for i in range(len(x)): v=(1-r)*x[i]+c[i]*a-r2*b; b=a; a=v; y[i]=v
    return y
def voice(seed,secs,pitch,mouth,rough,breath,env):
    r=np.random.default_rng(seed); n=int(secs*R); t=np.linspace(0,1,n); f0=np.interp(t,*zip(*pitch))*(1+.03*smooth(r,n,R/9)+.05*rough*smooth(r,n,R/70))
    out=0
    for det,amp in ((1,1),(1.012,.7),(.503,.6*rough+.2)):   # two throats slightly apart, and one an octave down
        ph=np.cumsum(f0*det)/R; out=out+amp*((ph%1)**2.2*2-1)
    out*=1-rough*.6*(.5+.5*np.sign(np.sin(2*np.pi*np.cumsum(28+14*smooth(r,n,R/8))/R)))   # the rattle
    out+=breath*r.normal(0,1,n)*(.6+.4*np.abs(smooth(r,n,R/20)))
    m=np.interp(t,*zip(*mouth)); o=res(out,350+550*m,110)+.9*res(out,1000+750*m,140)+.7*res(out,2500+500*m,220)+.35*res(out,3600+0*m,300)+.02*out
    o=o/np.abs(o).max(); o=np.tanh(o*(2+5*rough)); e=np.interp(t,*zip(*env)); return o*e
def room(x):
    y=np.concatenate([x,np.zeros(int(.35*R))])
    for d,g in ((.031,.28),(.047,.22),(.083,.16),(.121,.11),(.19,.07)): k=int(d*R); y[k:k+len(x)]+=g*x
    return y
for i,p in enumerate((520,430,610,360)):
    save(f"scream{i}",room(voice(i,1.5,[(0,p*.55),(.12,p*1.05),(.45,p*1.15),(.75,p*.95),(1,p*.5)],[(0,.1),(.12,1),(.7,.9),(1,.2)],.75,.35,[(0,0),(.06,.8),(.2,1),(.7,.85),(1,0)])))
for i,p in enumerate((82,70,96,62)):
    save(f"growl{i}",room(voice(20+i,1.1,[(0,p),(.4,p*1.25),(1,p*.8)],[(0,.15),(.5,.45),(1,.1)],1.,.25,[(0,0),(.15,.8),(.6,1),(1,0)])),.7)
for i,p in enumerate((250,310,215)):
    save(f"pain{i}",room(voice(40+i,.45,[(0,p*1.5),(.3,p*1.2),(1,p*.6)],[(0,.8),(1,.3)],.8,.5,[(0,.2),(.06,1),(.4,.7),(1,0)])))
r=np.random.default_rng(9)
n=int(.3*R); t=np.arange(n)/R; x=r.normal(0,1,n)*np.exp(-t*160)+.8*np.sin(2*np.pi*1900*t)*np.exp(-t*120)
k=int(.05*R); y=x.copy(); y[k:]+=.8*x[:-k]; y+=.5*np.convolve(r.normal(0,1,n),np.ones(30)/30,"same")*np.exp(-t*14)*3; save("bite",y)
n=int(.35*R); t=np.arange(n)/R; x=np.zeros(n)
for a in (0,.012,.021,.04,.052): i=int(a*R); m=n-i; x[i:]+=r.normal(0,1,m)*np.exp(-t[:m]*r.uniform(200,420))*r.uniform(.6,1)+np.sin(2*np.pi*r.uniform(700,1500)*t[:m])*np.exp(-t[:m]*150)*.7
save("crack",x+.5*np.sin(2*np.pi*95*t)*np.exp(-t*30))
