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

# ---- guns and what they hit
def low(x,f):   # gentle low-pass
    a=1-np.exp(-2*np.pi*f/R); y=np.zeros_like(x); v=0.
    for i in range(len(x)): v+=a*(x[i]-v); y[i]=v
    return y
def gun(seed,secs,crack,body,bodyf,tail,tailf,drop):
    r=np.random.default_rng(seed); n=int(secs*R); t=np.arange(n)/R; w=r.normal(0,1,n)
    x=1.3*w*np.exp(-t/crack)                                             # the crack
    x+=2.2*low(w,900)*np.exp(-t/body)+1.5*np.sin(2*np.pi*np.cumsum(bodyf*(1+drop*np.exp(-t*28)))/R)*np.exp(-t/body)   # the thump
    x+=2.6*low(r.normal(0,1,n),tailf)*np.exp(-t/tail)*np.minimum(1,t/.02)       # the hall answering
    for d,g in ((.043,.35),(.071,.28),(.118,.2),(.17,.13)): k=int(d*R); x[k:]+=g*low(x[:-k],2200)
    return np.tanh(1.6*x/np.abs(x).max()*1.8)
save("pistol",gun(1,.9,.006,.045,92,.22,700,1.6)); save("rifle",gun(2,.45,.005,.03,120,.10,900,1.4),.75); save("shotgun",gun(3,1.3,.012,.09,62,.33,520,1.8),.92); save("explosive",gun(4,1.2,.007,.07,70,.3,560,2.0),.9)
x=gun(5,2.2,.03,.30,38,.75,260,2.4); save("blast",x,.95)
r=np.random.default_rng(12)
def ping(fs,secs,dec,noise=.3):
    n=int(secs*R); t=np.arange(n)/R; x=noise*r.normal(0,1,n)*np.exp(-t*220)
    for f in fs: x+=r.uniform(.4,1)*np.sin(2*np.pi*f*t+r.uniform(0,6))*np.exp(-t*dec*(f/1500)**.5)
    return x
save("dry",np.concatenate([ping((3100,5200),.05,240),.7*ping((2300,4100),.07,260)]),.5)                    # the hammer falls on nothing
save("clack",np.concatenate([ping((900,2100,3300),.09,90,.8),.8*ping((700,1700,2900),.12,80,.8)]),.6)        # magazine or bolt
for i in range(3): save(f"metal{i}",ping((620+130*i,1480+90*i,2310,3720+210*i),.5,16,.8),.6)
for i in range(2): n=int(.5*R); t=np.arange(n)/R; f=np.interp(t,[0,.5],[3400-600*i,1300]); save(f"ricochet{i}",(np.sin(2*np.pi*np.cumsum(f*(1+.012*np.sin(t*150)))/R)+.25*r.normal(0,1,n))*np.exp(-t*7),.4)
for i in range(3): n=int(.25*R); t=np.arange(n)/R; save(f"stone{i}",low(r.normal(0,1,n),2600+500*i)*np.exp(-t*34)+.5*np.sin(2*np.pi*(150+20*i)*t)*np.exp(-t*50),.6)
for i in range(2): n=int(.3*R); t=np.arange(n)/R; save(f"wood{i}",low(r.normal(0,1,n),1800)*np.exp(-t*60)*1.4+np.sin(2*np.pi*(310+60*i)*t)*np.exp(-t*38)+.5*np.sin(2*np.pi*(720+90*i)*t)*np.exp(-t*55),.6)
for i in range(2):
    n=int(.7*R); x=np.zeros(n)
    for k in range(26): a=int(abs(r.normal(0,.12))*R); m=n-a; t=np.arange(m)/R; x[a:]+=r.uniform(.2,1)*np.sin(2*np.pi*r.uniform(2600,7500)*t)*np.exp(-t*r.uniform(18,70))
    x[:int(.03*R)]+=2*r.normal(0,1,int(.03*R)); save(f"glass{i}",x,.55)
for i in range(3): n=int(.22*R); t=np.arange(n)/R; save(f"flesh{i}",low(r.normal(0,1,n),700+180*i)*np.exp(-t*30)*2+.8*np.sin(2*np.pi*(85+10*i)*t)*np.exp(-t*34)+.25*r.normal(0,1,n)*np.exp(-t*120)*(np.sin(2*np.pi*38*t)>0),.7)
save("thud",low(r.normal(0,1,int(.3*R)),220)*np.exp(-np.arange(int(.3*R))/R*18),.8)
# ---- doors, footsteps, steam
def groan(secs,f,seed):   # a dry hinge: stick and slip
    r=np.random.default_rng(seed); n=int(secs*R); t=np.arange(n)/R; g=f*(1+.25*smooth(r,n,R/5)); ph=np.cumsum(g)/R; x=((ph%1)<.18).astype(float)*(1+.4*smooth(r,n,R/40)); y=0
    for q,b in ((420,60),(980,90),(1730,140),(2650,220)): y=y+res(x,q*np.ones(n),b)
    return y/np.abs(y).max()*np.sin(np.pi*np.minimum(1,t/secs))**.6
r=np.random.default_rng(31)
a=groan(1.05,46,3)*.5; k=ping((210,540,1230,2100),.35,22,1.); a[:len(k)]+=k*.7; save("door_open",room(a),.7)
k=ping((95,190,410,860,1500),.7,9,1.2)+2.2*low(r.normal(0,1,int(.7*R)),260)*np.exp(-np.arange(int(.7*R))/R*16); b=np.concatenate([groan(.35,70,4)*.35,k]); save("door_shut",room(b),.85)
for i in range(4): n=int(.2*R); t=np.arange(n)/R; save(f"step{i}",1.6*low(r.normal(0,1,n),420+90*i)*np.exp(-t*48)+.35*low(r.normal(0,1,n),3500)*np.exp(-t*70)+.12*r.normal(0,1,n)*np.exp(-((t-.05)/.02)**2),.5)
n=int(3*R); x=r.normal(0,1,n); x=x-low(x,1800); x*=.75+.25*smooth(r,n,R/9); f=int(.4*R); x[:f]=x[:f]*np.linspace(0,1,f)+x[-f:]*np.linspace(1,0,f); w=x[:-f]; w=w/np.abs(w).max()*.4
o=wave.open("sound/hiss.wav","wb"); o.setnchannels(1); o.setsampwidth(2); o.setframerate(R); o.writeframes((w*32767).astype("<i2").tobytes()); o.close()
