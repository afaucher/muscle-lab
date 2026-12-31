"""python lab/skeletons/build.py: fills in the small pictures at the top of the review sheet, after creatures/twenty.py and creatures/muscles.py"""
import sys,json,base64,io,re; sys.path[:0]=["creatures"]
from multiprocessing import Pool
SC=dict(human="#e6dcc3",ostrich="#78b4dc",greyhound="#b4d068",gorilla="#c2a0ea",chimpanzee="#eda25c",new="#ff6a5c",horse="#e6b3a6",snake="#5fc9a0",alligator="#8fae4e"); MC=dict(human="#c04a42",ostrich="#8f7be0",greyhound="#9db24a",horse="#c98a4b",new="#35b3bd"); LONG={2:-60,4:-45,5:-45,6:-60,7:-50,8:-45,10:-55,11:-55,12:-50,13:-60}
def go(n):
    import twenty as T,numpy as np; from PIL import Image; from look import splat
    import muscles as U; C,fl=U.build(n) if n in U.DO else (T.make([n])[0],None); hx=lambda c: tuple(int(c[i:i+2],16) for i in (1,3,5)); im=splat([(b.V,b.F,hx(SC[b.src])) for b in C.bones]+[(m.V,m.F,hx(MC[m.src])) for m in (fl.out if fl else [])],(LONG.get(n,-30),10),440,440,[]); a=np.asarray(im.convert("RGB")).astype(int); bg=a[0,0]; m=np.abs(a-bg).sum(2)<12; o=np.dstack([a,np.where(m,0,255)]).astype("u1"); f=io.BytesIO(); Image.fromarray(o,"RGBA").resize((220,220),Image.BOX).save(f,"WEBP",quality=70); return C.name,"data:image/webp;base64,"+base64.b64encode(f.getvalue()).decode()
if __name__=="__main__":
    with Pool(10) as P: R=P.map(go,range(1,21),1)
    p="lab/skeletons/index.html"; s=open(p,encoding="utf8").read(); s=re.sub(r"const TH=/\*THUMBS\*/.*;\n",lambda m:"const TH=/*THUMBS*/"+json.dumps(R)+";\n",s); open(p,"w",encoding="utf8",newline="\n").write(s); print(len(s)//1024,"KB")
