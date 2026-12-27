import pickle,json,re,numpy as np,collections
from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
o,par=pickle.load(open('z.pkl','rb')); M=o["4: Muscular system"]; I=o["2: Muscular insertions"]; B=o["1: Skeletal system"]
def chain(n):
    r=[]
    while par.get(n): n=par[n]; r.append(re.sub(r"\.g$","",n))
    return r
SOFT=re.compile(r"ascia|aponeuro|tract|sept|etinac|ligament|linea|bursa|sheath|tarsus|tendinous|calcaneal tendon|Common tend|arch|Trochlea|capsule|Inguinal|raphe",re.I)
side=lambda n: n.endswith((".r",".l"))
base=lambda n: re.sub(r"\.(r|l)$","",n)
mus={}
for n,g in M.items():
    if n.endswith(".l") or n.endswith(".g") or n.endswith(".j") or n.endswith(".t"): continue
    b=base(n)
    if SOFT.search(b) and not re.search(r"rectus|muscle|fasciae latae",b,re.I): continue
    if "Bursa" in g["mats"] or "Fascia" in g["mats"][:1]: continue
    mus[n]=g
print(len(mus)); 
key=lambda s: re.sub(r"\b(muscles?|\(|\))","",s.lower()).replace("(","").replace(")","").replace("  "," ").strip()
ins={}
for n,g in I.items():
    m=re.match(r"(.*)\.([oe])(\d*)([rl])$",n)
    if m and m[4]=="r": ins.setdefault(key(m[1]),{"o":[],"e":[]})[m[2]].append((re.sub(r"\.(r|l)$","",g["parent"] or "?"),n))
def vol(g): v=g["v"]; t=v[g["f"]]; return abs(np.einsum("ij,ij->i",t[:,0],np.cross(t[:,1],t[:,2])).sum()/6)
miss=[n for n in mus if key(base(n)) not in ins]; un=[k for k in ins if k not in {key(base(n)) for n in mus}]
print("no patches:",[base(n) for n in miss]); print("patches unmatched:",un)
pickle.dump((mus,dict(ins)),open("cat0.pkl","wb"))
print([(base(n),round(vol(g)*1e6)) for n,g in list(mus.items())[:12]])
