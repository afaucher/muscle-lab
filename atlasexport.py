import pickle,json,re,os,numpy as np,collections,fast_simplification as fs
from muscle_pose import *
rows,mus=pickle.load(open("cat.pkl","rb")); o,par=pickle.load(open("z.pkl","rb")); I=o["2: Muscular insertions"]; M=o["4: Muscular system"]; Bn=o["1: Skeletal system"]; OUT="atlas"; os.makedirs(OUT,exist_ok=True)
# cables that stand for each real muscle
C={r"^Vastus lateralis":"vaslat",r"^Vastus medialis":"vasmed",r"^Vastus intermedius":"vasint",r"^Rectus femoris":"recfem",r"^Long head of biceps femoris":"bflh",r"^Short head of biceps femoris":"bfsh",r"^Semimembranosus":"semimem",r"^Semitendinosus":"semiten",r"^Gluteus maximus":"glmax\\d",r"^Gluteus medius":"glmed\\d",r"^Gluteus minimus":"glmin\\d",r"^Iliacus":"iliacus",r"^Psoas major":"psoas|Ps_.*",r"^Adductor longus":"addlong",r"^Adductor brevis":"addbrev",r"^Adductor magnus":"addmag.*",r"^Sartorius":"sart",r"^Gracilis":"grac",r"^Tensor fasciae":"tfl",r"^Piriformis":"piri",r"^Lateral head of gastroc":"gaslat",r"^Medial head of gastroc":"gasmed",r"^Soleus":"soleus",r"^Tibialis anterior":"tibant",r"^Tibialis posterior":"tibpost",r"^Fibularis longus":"perlong",r"^Fibularis brevis":"perbrev",r"^Extensor digitorum longus":"edl",r"^Extensor hallucis longus":"ehl",r"^Flexor digitorum longus":"fdl",r"^Flexor hallucis longus":"fhl",
r"^Clavicular part of deltoid":"DELT1",r"^Acromial part of deltoid":"DELT2",r"^Scapular spinal part of deltoid":"DELT3",r"^Supraspinatus":"SUPSP",r"^Infraspinatus":"INFSP",r"^Subscapularis":"SUBSC",r"^Teres minor":"TMIN",r"^Teres major":"TMAJ",r"^Clavicular head of pectoralis major":"PECM1",r"^Sternocostal head of pectoralis major":"PECM2",r"Abdominal part of pectoralis major":"PECM3",r"^Latissimus":"LAT\\d",r"^Coracobrachialis":"CORB",r"^Long head of biceps brachii":"BIClong",r"^Short head of biceps brachii":"BICshort",r"^Brachialis":"BRA",r"^Brachioradialis":"BRD",r"^Long head of triceps":"TRIlong",r"^Lateral head of triceps":"TRIlat",r"^Medial head of triceps":"TRImed",r"^Anconeus":"ANC",r"^Supinator":"SUP",r"^Superficial head of pronator teres":"PT",r"^Pronator quadratus":"PQ",r"^Extensor carpi radialis longus":"ECRL",r"^Extensor carpi radialis brevis":"ECRB",r"^Humeral head of extensor carpi ulnaris":"ECU",r"^Flexor carpi radialis":"FCR",r"^Humeral head of flexor carpi ulnaris":"FCU",r"^Palmaris longus":"PL",r"^Humero-ulnar head of flexor digitorum superficialis":"FDS\\d",r"^Flexor digitorum profundus":"FDP\\d",r"^Extensor digitorum$":"EDC\\d",r"^Extensor digiti minimi":"EDM",r"^Extensor indicis":"EIP",r"^Extensor pollicis longus":"EPL",r"^Extensor pollicis brevis":"EPB",r"^Abductor pollicis longus":"APL",r"^Flexor pollicis longus":"FPL",r"^Opponens pollicis":"OP",r"^Dorsal interossei muscles of hand":"RI\\d",r"^Palmar interossei":"UI_UB\\d",r"^Lumbrical muscles of hand":"LU_RB\\d",
r"^Rectus abdominis":"rect_abd",r"^External abdominal oblique":"EO\\d",r"^Internal abdominal oblique":"IO\\d",r"^Iliocostalis (lumborum|thoracis)":"IL_.*",r"^Longissimus thoracis":"LTp.*",r"^Multifidus (lumborum|thoracis)":"MF_.*",r"^Quadratus lumborum":"QL_.*"}
# textbook attachments where the atlas has no marked patch
FIX={"Tensor fasciae latae":("Hip bone","Iliotibial tract (to the shin bone)"),"Gluteus maximus muscle":("Hip bone, sacrum, tailbone","Iliotibial tract, femur"),"Gluteus minimus muscle":("Hip bone","Femur"),"Pectineus muscle":("Hip bone","Femur"),"Adductor brevis":("Hip bone","Femur"),"Adductor minimus":("Hip bone","Femur"),"Fibularis longus muscle":("Fibula","First metatarsal, medial cuneiform"),"Tibialis posterior muscle":("Tibia, fibula, membrane between them","Navicular, medial cuneiform"),"Plantaris muscle":("Femur","Calcaneus"),"Psoas major":("Vertebrae T12 to L5","Femur"),"Short head of biceps femoris":("Femur","Fibula"),"Extensor hallucis brevis":("Calcaneus","Proximal phalanx of big toe"),"Extensor digitorum brevis":("Calcaneus","Second to fourth toes"),"Extensor carpi radialis brevis":("Humerus","Third metacarpal bone"),"Extensor digiti minimi":("Humerus","Little finger"),"Extensor digitorum":("Humerus","Second to fifth fingers"),"Quadratus lumborum muscle":("Hip bone","Twelfth rib, lumbar vertebrae"),"Iliocostalis lumborum muscle":("Sacrum, hip bone","Lower ribs"),"Iliocostalis thoracis muscle":("Lower ribs","Upper ribs"),"Longissimus thoracis muscle":("Sacrum, lumbar vertebrae","Thoracic vertebrae, ribs"),"Multifidus lumborum muscle":("Sacrum, lumbar vertebrae","Vertebrae two to four levels up"),"Multifidus thoracis muscle":("Thoracic vertebrae","Vertebrae two to four levels up"),"Flexor carpi radialis":("Humerus","Second metacarpal bone"),"Palmaris longus muscle":("Humerus","Palmar aponeurosis"),"Pronator quadratus":("Ulna","Radius"),"Humeral head of flexor carpi ulnaris":("Humerus","Pisiform bone"),"Humero-ulnar head of flexor digitorum superficialis":("Humerus, ulna","Middle phalanges of the fingers"),"Radial head of flexor digitorum superficialis":("Radius","Middle phalanges of the fingers"),"Humeral head of extensor carpi ulnaris":("Humerus","Fifth metacarpal bone"),"Ulnar head of extensor carpi ulnaris":("Ulna","Fifth metacarpal bone"),"Superficial head of pronator teres":("Humerus","Radius"),"Deep head of pronator teres":("Ulna","Radius"),"Short head of biceps brachii":("Scapula","Radius"),"Clavicular head of pectoralis major muscle":("Clavicle","Humerus"),"Platysma":("Skin and fascia of upper chest","Mandible, skin of lower face"),"External abdominal oblique muscle":("Fifth to twelfth ribs","Linea alba, hip bone"),"Internal abdominal oblique muscle":("Hip bone, thoracolumbar fascia","Lower ribs, linea alba"),"Transversus abdominis muscle":("Lower ribs, thoracolumbar fascia, hip bone","Linea alba"),"Popliteus muscle":("Femur","Tibia"),"Medial head of gastrocnemius":("Femur","Calcaneus, through the Achilles tendon"),"Lateral head of gastrocnemius":("Femur","Calcaneus, through the Achilles tendon"),"Soleus muscle":("Tibia, fibula","Calcaneus, through the Achilles tendon")}
for q in ("Vastus lateralis","Vastus medialis","Vastus intermedius"): FIX[q+" muscle"]=("Femur","Patella, then tibia")
FIX["Rectus femoris muscle"]=("Hip bone","Patella, then tibia")
SOFTG=[(r"compartment of thigh","Fascia lata"),(r"gluteal","Gluteal fascia, fascia lata"),(r"compartment of leg","Crural fascia"),(r"compartment of arm","Brachial fascia"),(r"compartment of forearm","Antebrachial fascia"),(r"Muscles of foot","Plantar aponeurosis, dorsal foot fascia"),(r"Muscles of hand","Palmar aponeurosis, dorsal hand fascia"),(r"Muscles of abdomen","Abdominal fascia, linea alba"),(r"Epaxial|back|Erector|Dorsal","Thoracolumbar fascia"),(r"neck|Infrahyoid|Suprahyoid|Cervical|Suboccip","Cervical fascia"),(r"thorax|Thoracic","Pectoral and chest wall fascia"),(r"Rotator|Scapulo|Deltoid","Deltoid and shoulder fascia"),(r"upper limb","Brachial fascia"),(r"head|Facial|Mastic","Skin and thin facial fascia"),(r"pelvi|Perineal","Pelvic fascia"),(r"lower limb","Fascia lata")]
WALL=[(r"Anterior compartment of thigh","Lateral and medial intermuscular septa"),(r"Medial compartment of thigh","Medial and posterior septa"),(r"Posterior compartment of thigh","Lateral and posterior septa"),(r"Anterior compartment of leg","Anterior septum, interosseous membrane"),(r"Lateral compartment of leg","Anterior and posterior septa"),(r"Deep part of posterior compartment of leg","Transverse septum, interosseous membrane"),(r"posterior compartment of leg","Posterior and transverse septa"),(r"compartment of arm","Medial and lateral intermuscular septa"),(r"compartment of forearm","Interosseous membrane of forearm")]
nice=lambda s: (s[0].upper()+s[1:]) if s else s
def clean(n):
    n=re.sub(r"\bmuscles?\b","",n).replace("(","").replace(")","").replace("Bucinator","Buccinator").replace("Scapular spinal part","Spinal part").replace("  "," ").strip(); return nice(n)
# joint torques, right side, standing with a slight bend
m=build(); c=MusclePose(m); d=c.d; nm=[mujoco.mj_id2name(m,mujoco.mjtObj.mjOBJ_ACTUATOR,i) for i in range(m.nu)]; jn=[mujoco.mj_id2name(m,3,j) for j in c.ind]
q,G=c.full(target(c,dict(hip_flexion_r=15,knee_angle_r=20,shoulder_elv_r=35,elv_angle_r=45,elbow_flexion_r=60))); d.qpos[:]=q; d.act[:]=0; mujoco.mj_forward(m,d); f0=d.actuator_force.copy(); d.act[:]=1; mujoco.mj_forward(m,d); g=d.actuator_force-f0
mom=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); R=(mom@G)
MV=[("Leg","Lift thigh","hip_flexion_r",1),("Leg","Push thigh back","hip_flexion_r",-1),("Leg","Swing leg out","hip_adduction_r",-1),("Leg","Pull leg in","hip_adduction_r",1),("Leg","Straighten knee","knee_angle_r",-1),("Leg","Bend knee","knee_angle_r",1),("Leg","Lift toes","ankle_angle_r",1),("Leg","Push off","ankle_angle_r",-1),
("Arm","Raise arm","shoulder_elv_r",1),("Arm","Pull arm down","shoulder_elv_r",-1),("Arm","Bend elbow","elbow_flexion_r",1),("Arm","Straighten elbow","elbow_flexion_r",-1),("Arm","Grip","GRIP",1),("Arm","Open hand","GRIP",-1),
("Trunk","Stand upright","flex_extension",1),("Trunk","Curl forward","flex_extension",-1)]
fing=[jn.index(x) for x in ("mcp2_flexion_r","mcp3_flexion_r","mcp4_flexion_r","mcp5_flexion_r")]
rx=lambda n: next((v for k,v in C.items() if re.search(k,n)),None)
used=set(); names=[clean(r["name"]) for r in rows]
def torque(pat):
    if not pat: return None,0
    mid=[i for i,n in enumerate(nm) if re.fullmatch(f"({pat})(_r)?",n) and not n.endswith("_l")]; used.update(mid)
    t=[]
    for _,_,j,s in MV:
        a=sum(R[mid,k]*g[mid] for k in fing) if j=="GRIP" else R[mid,jn.index(j)]*g[mid]; t.append(float((s*a).sum()))
    return t,len(mid)
split=collections.Counter(rx(r["name"].strip()) for r in rows if rx(r["name"].strip()))
V=[];F=[];X=[];meta=[];nv=nf=0; colr=re.compile("endon")
def emit(v,f,mi=None,mats=None,keep=None):
    """decimate, normals, tendon mask"""
    global nv,nf
    v0,f0_=v,f; _,ix,inv=np.unique(np.round(v,5),axis=0,return_index=True,return_inverse=True); vv=v[ix]; ff=inv.ravel()[f]; ok=(ff[:,0]!=ff[:,1])&(ff[:,1]!=ff[:,2])&(ff[:,0]!=ff[:,2]); ff=ff[ok]
    ten=np.zeros(len(vv))
    if mi is not None:
        tt=np.array([bool(colr.search(x)) for x in mats] or [False])[np.minimum(mi,max(0,len(mats)-1))][ok]; cnt=np.zeros(len(vv)); 
        for k in range(3): np.add.at(ten,ff[:,k],tt); np.add.at(cnt,ff[:,k],1)
        ten/=np.maximum(cnt,1)
    a,b=vv,ff
    if keep and len(ff)>keep*1.1: a,b=fs.simplify(vv.astype(np.float32),ff.astype(np.int32),target_reduction=1-keep/len(ff)); a=a.astype(float)
    n=np.zeros_like(a)
    for k in range(3):
        p,q_,r_=a[b[:,k]],a[b[:,(k+1)%3]],a[b[:,(k+2)%3]]; x=np.cross(q_-p,r_-p); l=np.linalg.norm(x,axis=1); np.add.at(n,b[:,k],x/(l[:,None]+1e-20)*np.arctan2(l,((q_-p)*(r_-p)).sum(1))[:,None])
    n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-20
    if np.einsum("ij,ij->",a[b[:,0]]-a.mean(0),np.cross(a[b[:,1]]-a.mean(0),a[b[:,2]]-a.mean(0)))<0: b=b[:,::-1]; n=-n
    from scipy.spatial import cKDTree
    te=ten[cKDTree(vv).query(a)[1]]; V.append(a);F.append(b);X.append(np.c_[np.nan_to_num(n)*127,te*127]); r=[nv,len(a),nf,len(b)]; nv+=len(a);nf+=len(b); return r
bonecv=lambda L:", ".join(sorted({re.sub(r"^Vertebra ","Vertebra ",b) for b in L}))
short=lambda L: (bonecv(L) if len(L)<=4 else bonecv(L[:3])+f" and {len(L)-3} more")
fallback=0
for r in rows:
    g_=mus[r["id"]]; k=int(np.clip(len(g_["f"])*.35,260,2600)); rng=emit(g_["v"],g_["f"],g_["mi"],g_["mats"],k); t,nc=torque(rx(r["name"].strip())); 
    if t: share=r["vol"]/sum(q["vol"] for q in rows if rx(q["name"].strip())==rx(r["name"].strip())); t=[round(x*share,1) for x in t]
    ch=" / ".join(r["chain"]); nme=r["name"]; oe=FIX.get(nme); 
    a,b=(oe if oe else (short(r["o"]),short(r["e"]))); est=not oe and not (r["o"] and r["e"])
    if est: fallback+=1
    meta.append(dict(n=clean(nme),g=rng,s=1 if r["id"].endswith(".r") else 0,L=r["layer"],x=r["exposed"],u=[clean(x) for x in r["under"]],a=a,b=b,t=" , ".join(r["touch"][:5]) if est else "",v=r["vol"],td=r["tendon"],cp=next((x for x in r["chain"] if "ompartment" in x),r["chain"][0] if r["chain"] else ""),sf=next((v for p,v in SOFTG if re.search(p,ch,re.I)),"Local fascia"),w=next((v for p,v in WALL if re.search(p,ch)),""),q=t,c=nc))
print("cables unused:",sorted({re.sub(r'_[rl]$','',nm[i]) for i in range(m.nu) if i not in used and not nm[i].endswith('_l')})); print("muscles with cables",sum(1 for x in meta if x["q"]),"of",len(meta),"| attachments only estimated:",fallback)
soft=[]
for n,g_ in M.items():
    if n.endswith((".l",".g",".j",".t")): continue
    b=re.sub(r"\.r$","",n)
    if n in mus or not re.search(r"ascia|aponeur|tract|sept|etinac|Inguinal|Linea alba|Calcaneal tendon|patellar",b) or re.search("rectus|muscle|depressor|bursa",b,re.I) : continue
    soft.append(dict(n=b,g=emit(g_["v"],g_["f"],keep=int(np.clip(len(g_["f"])*.4,150,2500))),s=1 if n.endswith(".r") else 0))
bone=[]
for n,g_ in Bn.items():
    if n.endswith((".l",".g",".j",".t",".i")) or len(g_["f"])<40 or re.search(r"inus|cells|artilage of (nose|ear)|sulcus|groove|region|surface|canal|foramen",n,re.I): continue
    bone.append(dict(n=re.sub(r"\.r$","",n),g=emit(g_["v"],g_["f"],keep=int(np.clip(len(g_["f"])*.3,120,3000))),s=1 if n.endswith(".r") else 0))
pat=[]
for i,r in enumerate(rows):
    for z in "oe":
        for p in r[z+"p"][:30]: pat.append(dict(m=i,z=z,g=emit(I[p]["v"],I[p]["f"],keep=None)))
Vv=np.concatenate(V); Vv=Vv-np.array([0,0,0]); print("bounds",Vv.min(0).round(2),Vv.max(0).round(2),"tris",nf,"verts",nv,"muscle tris",sum(x["g"][3] for x in meta),"soft",len(soft),"bone",len(bone),"patch",len(pat))
(Vv*16000).round().astype("<i2").tofile(OUT+"/v.bin"); np.concatenate(X).round().clip(-127,127).astype("i1").tofile(OUT+"/n.bin"); np.concatenate(F).astype("<u4").tofile(OUT+"/f.bin")
lt=json.load(open("legtest.json")); json.dump(dict(muscles=meta,soft=soft,bones=bone,patches=pat,moves=[[a,b] for a,b,_,_ in MV],support=lt["support"],knee=lt["knee"]),open(OUT+"/atlas.json","w"),separators=(",",":"))
print([ (s["n"]) for s in soft]); print([b["n"] for b in bone][:300:9]); os.system("ls -la atlas")
for i,(a,b,_,_) in enumerate(MV): top=sorted(meta,key=lambda x:-(x["q"][i] if x["q"] else 0))[:4]; print(a,b,round(sum(max(0,x["q"][i]) for x in meta if x["q"])),[(x["n"],float(x["q"][i])) for x in top if x["q"]])
