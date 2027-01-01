"""Write species/horse_model from the open tables of van Bijlert et al. 2024 (CC BY 4.0):
python anatomy/tools/from_horse_model.py <Supplementary Data File S1.xlsx>
The tables place everything in one set of axes, horse standing; here each bone gets its own, set at its joint."""
import sys,os,re,zipfile; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import xml.etree.ElementTree as ET,numpy as np,mujoco; from fmt import ROOT,save; from rebuild import build
def sheets(f):
    z=zipfile.ZipFile(f); n="{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"; X=lambda p:ET.fromstring(z.read(p))
    words=["".join(t.text or "" for t in s.iter(n+"t")) for s in X("xl/sharedStrings.xml")]; out=[]
    for i in range(1,len(list(X("xl/workbook.xml").iter(n+"sheet")))+1):
        rows=[]
        for r in X(f"xl/worksheets/sheet{i}.xml").iter(n+"row"):
            d={}
            for c in r.iter(n+"c"):
                v=c.find(n+"v"); col=re.match("[A-Z]+",c.get("r"))[0]
                if v is not None: d[col]=words[int(v.text)] if c.get("t")=="s" else float(v.text)
            rows.append(d)
        out.append(rows)
    return out
P=sheets(sys.argv[1]); SRC=dict(src="vanbijlert2024",how="model"); r=lambda x,n=6:[r(y,n) for y in x] if hasattr(x,"__len__") else round(float(x),n)
NAME=dict(torso="trunk",tail="tail",head="skull",neck="neck",scapula="scapula",humerus="humerus",forearm="forearm",metacarpus="fore_cannon",finger="fore_digit",thigh="femur",shank="tibia",metatarsus="hind_cannon",toe="hind_digit")
seg=lambda b: NAME[b[:-2]]+b[-2:] if b[-2:] in("_r","_l") else NAME[b]
# model joint: our name, family, freedom, direction of the axis that makes bending positive (the axis is the body's right)
JOINT=dict(hip=("hip","ball","hip_flexion",1),knee=("stifle","rolling_hinge","stifle_flexion",-1),ankle=("hock","hinge","hock_flexion",1),MTP=("hind_fetlock","hinge","hind_fetlock_flexion",-1),SCT=("shoulder_sling","sling","scapula_rotation",1),shoulder=("shoulder","ball","shoulder_flexion",-1),elbow=("elbow","hinge","elbow_flexion",1),wrist=("carpus","hinge","carpus_flexion",-1),MCP=("fore_fetlock","hinge","fore_fetlock_flexion",-1))
mass={a["A"]:a for a in P[0] if "K" in a and "D" in a and "A" in a and "total" not in a["A"]}
centre={a["A"]:a for a in P[1] if "F" in a and isinstance(a.get("B"),float)}; child={a["F"]:k for k,a in centre.items()}
xyz=lambda a,*k: np.array([a[c] for c in k]); segs=[]; joints=[]; org={}
for body,k in child.items(): org[body]=xyz(centre[k],"B","C","D")
order=["torso","neck","head","tail"]+[b+s for s in("_r","_l") for b in("scapula humerus forearm metacarpus finger thigh shank metatarsus toe".split())]
for b in order:
    left=b.endswith("_l"); a=mass[b[:-2]+"_r" if left else b]; f=np.array([1,1,-1 if left else 1])
    I=[a[c] for c in "DEFGHI"]; T=np.array([[I[0],I[3],I[4]],[I[3],I[1],I[5]],[I[4],I[5],I[2]]])*np.outer(f,f); com=xyz(a,"K","L","M")*f   # the table lists tensor entries: the neck, rising forwards, has Ixy below zero
    w,V=np.linalg.eigh(T); V[:,0]*=np.linalg.det(V); q=np.zeros(4); mujoco.mju_mat2Quat(q,V.reshape(9))
    par=centre[child[b]]["E"]; par=None if par=="ground" else par
    o=dict(name=seg(b),parent=par and seg(par),pos_m=r(org[b]-(org[par] if par else 0)),quat_wxyz=[1,0,0,0],mass_kg=r(a["B"]),com_m=r(com-org[b]),inertia_kgm2=r(w,8),inertia_quat_wxyz=r(q,8),**SRC)
    if b[-2:] in("_r","_l"): o["side"]=b[-1]
    if w[2]>w[0]+w[1]:
        cap=w[0]+w[1]; o["inertia_kgm2"]=dict(v=r([w[0],w[1],cap-1e-6],8),how="estimated",note=f"The published values give a largest inertia of {w[2]:.4f}, {100*(w[2]/cap-1):.0f}% more than any solid body can have next to the other two. Lowered to the limit.")
    if b=="tail": o["note"]="Inertia sculpted by the authors around the tail bones; not measured."
    segs.append(o)
    k=child[b]; j=dict(name="root" if par is None else k if k[-2:] not in("_r","_l") else JOINT[k[:-2]][0]+k[-2:],child=seg(b),parent=par and seg(par))
    if par is None: j.update(family="free",dofs=[dict(name="root_"+n,type="slide" if i<3 else "hinge",axis=[int(i%3==c) for c in range(3)],centre_m=[0,0,0]) for i,n in enumerate(("x","y","z","rx","ry","rz"))],src="musclelab",how="derived")
    elif k[-2:] in("_r","_l"): _,fam,d,sg=JOINT[k[:-2]]; j.update(family=fam,dofs=[dict(name=d+k[-2:],type="hinge",axis=[0,0,sg],centre_m=[0,0,0])],side=k[-1],**SRC)
    else: j.update(family="spinal",dofs=[],note="The table gives the place of this joint but no motion; it is held still here.",**SRC)
    joints.append(j)
groups={}
for a in P[4]:
    if isinstance(a.get("I"),float): groups[a["D"]]=dict(title=a["A"],line=a["H"],mass=a["E"],L0=a["I"],LT=a["J"],F=a["K"])
pts={}
for a in P[5]:
    m=re.match(r"([A-Za-z]+)_([rl])_(or|via|ins)",a.get("A",""))
    if m: pts.setdefault((m[1],m[2]),[]).append((a["B"],xyz(a,"C","D","E")))
total=sum(s["mass_kg"] for s in segs); mus=[]
for (g,s),p in sorted(pts.items(),key=lambda x:(x[0][1]!="r",list(groups).index(x[0][0]))):
    G=groups[g]; mus.append(dict(name=re.sub("[ ,-]+","_",G["title"].lower())+"_"+s,side=s,path=[dict(segment=seg(b),pos_m=r(x-org[b])) for b,x in p],mass_kg=dict(v=r(G["mass"]*total,4),how="derived",note="Share of body weight times this body's weight."),fibre_length_m=dict(v=r(G["L0"],5),note="Fitted by the authors to the range each joint uses, not dissected."),tendon_slack_m=r(G["LT"],5),peak_force_N=r(G["F"],1),note=f"A group of muscles with one line of pull, drawn along {G['line']}.",**SRC))
S=dict(format="musclelab-anatomy",version=1,species="horse_model",latin="Equus ferus caballus",group="mammal",skeleton="internal",licence="Rearranged from the supplementary tables of van Bijlert et al. 2024, CC BY 4.0",reference_body=dict(mass_kg=r(total,2),note="Sum of the segments. One mounted skeleton, with weights scaled from Dutch Warmbloods (Buchner et al. 1997)."),frame=dict(forward=[1,0,0],left=[0,0,-1],up=[0,1,0]),
 conventions="Joint angles are zero in the standing pose, positive when bending; the shoulder blade turns positive when its lower end goes forward. Lever arms are positive when the muscle bends the joint.",
 gaps=["Every limb joint is a hinge in the side view: no sideways motion or twist, though the real hip and shoulder are balls.","No joint limits: the paper gives none.","Back, neck, poll and tail do not bend.","Muscles are 25 groups a side, not single muscles; for those see species/horse. Belly, back and neck muscles are absent.","No bone surfaces: they are in the Shadowfax files on SimTK, which needs an account.","Some muscle weights behind the groups came from reindeer, where no horse numbers exist.","Fibre lengths are fitted, and pennation was taken as zero by the authors, so it is left out."],
 segments=segs,joints=joints,muscles=mus,poses=dict(stand=dict(values={},src="vanbijlert2024",how="model")))
m=build(S); d=mujoco.MjData(m)
def L(j=None,e=0): d.qpos[:]=0; d.qpos[j or 0]=e; mujoco.mj_fwdPosition(m,d); return d.ten_length.copy()
for j in range(6,m.njnt):
    h=1e-4; A=-(L(j,h)-L(j,-h))/2/h
    for i,u in enumerate(mus):
        if abs(A[i])>1e-3: u.setdefault("lever_arms",[]).append(dict(dof=m.joint(j).name,arm_m=r(A[i],4),pose="stand",src="musclelab",how="derived"))
os.makedirs(os.path.join(ROOT,"species","horse_model"),exist_ok=True); save(S,os.path.join(ROOT,"species","horse_model","species.json")); print(len(segs),"segments",len(joints),"joints",len(mus),"muscles",round(total,2),"kg")
