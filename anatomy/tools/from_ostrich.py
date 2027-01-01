"""Write species/ostrich from two open models:
python anatomy/tools/from_ostrich.py <ostrichrl .../models/ostrich folder> <an Ostrich_*.osim> <peerj-09-12574-s002.xlsx> [keep]
`keep` leaves the bone files alone.
Body, bones and lines of pull: OstrichRL (MIT). Leg muscle strength, fibres, tendons, pennation: the OpenSim model it was
built from (CC0). Measured muscle weights and cross-sections: the 45-species table (CC BY 4.0)."""
import sys,os,re,glob,subprocess,tempfile; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import xml.etree.ElementTree as ET,numpy as np,mujoco
from fmt import ROOT,save; from rebuild import build
D,OSIM,XLSX=sys.argv[1:4]; KEEP='keep' in sys.argv; OUT=os.path.join(ROOT,"species","ostrich"); O=mujoco.mjtObj
r=lambda x,n=6:[r(y,n) for y in x] if hasattr(x,"__len__") else round(float(x),n)
m=mujoco.MjModel.from_xml_path(D+"/ostrich.xml"); d=mujoco.MjData(m); mujoco.mj_forward(m,d)
N=lambda t,i: mujoco.mj_id2name(m,t,i); RL=dict(src="ostrichrl",how="model")
SEG=dict(ostrich="trunk",head="skull"); SEG.update({f"vertebra{i}":f"neck_{i}" for i in range(1,18)})
for s in "rl":
    SEG.update({f"{s}_{a}":f"{b}_{s}" for a,b in(("femur","femur"),("tibiotarsus","tibiotarsus"),("tarsometatarsus","tarsometatarsus"),("pes","toes"))})
    o="l" if s=="r" else "r"; SEG.update({f"humerus{s}":f"humerus_{o}",f"radius{s}":f"forearm_{o}"})   # the wings' names are swapped in the original: "r" sits on the left leg's side
seg=lambda i: SEG[N(O.mjOBJ_BODY,i)]
# joint -> (name, sign on the original axis so that bending / outward is positive)
def dof(n):
    if n.startswith("root"): return "root_"+dict(root_x="x",root_y="y",root_z="z",root_rot_x="rx",root_rot_y="ry",root_rot_z="rz")[n],1
    s,j,a=(n.split("_")+[""])[:3] if n[:2] in("r_","l_") else (None,*n.split("_"))
    if s: k,g=dict(hip_x=("hip_abduction",-1 if s=="r" else 1),hip_y=("hip_flexion",-1),hip_z=("hip_outward_twist",-1 if s=="r" else 1),knee_y=("knee_flexion",1),knee_z=("knee_outward_twist",-1 if s=="r" else 1),ankle_y=("ankle_flexion",-1),mtp_y=("toe_flexion",1))[f"{j}_{a}"]; return f"{k}_{s}",g
    b="head" if j=="head" else "neck_"+j[1:]; return b+("_flexion" if a=="y" else "_sideways"),1
SGN={}; segs=[]; joints=[]; notes={"trunk":"Inertia is in round numbers, so set by hand by the authors, not computed."}
raw={}
for f in("legs","neck","torso"):
    def walk(e,b):
        for c in e:
            if c.tag=="inertial": raw[b]=[float(x) for x in c.get("diaginertia").split()],[float(x) for x in c.get("quat").split()]
            if c.tag=="body": walk(c,c.get("name"))
    walk(ET.parse(f"{D}/bones/{f}.xml").getroot(),"ostrich")
for i in range(1,m.nbody):
    n=seg(i); p=m.body_parentid[i]; I,q=raw.get(N(O.mjOBJ_BODY,i),(m.body_inertia[i],m.body_iquat[i])); q=np.array(q)/np.linalg.norm(q); w=sorted(I)
    o=dict(name=n,parent=seg(p) if p else None,pos_m=r(m.body_pos[i] if p else [0,0,0]),quat_wxyz=r(m.body_quat[i]),mass_kg=r(m.body_mass[i]),com_m=r(m.body_ipos[i]),inertia_kgm2=r(I,9),inertia_quat_wxyz=r(q,8),**RL)
    if n[-2:] in("_r","_l"): o["side"]=n[-1]
    if w[2]>w[0]+w[1]:
        cap=w[0]+w[1]; J=[min(x,cap-1e-9) for x in I]; o["inertia_kgm2"]=dict(v=r(J,9),how="estimated",note=f"The model's largest inertia, {w[2]:.3g}, is {100*(w[2]/cap-1):.0f}% more than any solid body can have next to the other two. Lowered to the limit.")
    if n=="trunk": o["inertia_kgm2"]=dict(v=r(I,9),how="estimated",note=notes["trunk"]); o["note"]="Ribcage, pelvis, tail and all soft parts, without neck and wings."
    if "humerus" in n or "forearm" in n: o["note"]="The original file has left and right wing swapped; named here by where they sit. Weight is the bone volume at the simulator's default density."
    segs.append(o); a,k=m.body_jntadr[i],m.body_jntnum[i]; ds=[]
    for j in range(a,a+k):
        nm,g=dof(N(O.mjOBJ_JOINT,j)); SGN[j]=(nm,g); q=dict(name=nm,type="slide" if m.jnt_type[j]==2 else "hinge",axis=r(m.jnt_axis[j]*g),centre_m=r(m.jnt_pos[j]))
        if m.jnt_limited[j]: q["range_deg"]=r(sorted(np.degrees(m.jnt_range[j]*g)),2)
        if p: q["sim"]=dict(damping=r(m.dof_damping[m.jnt_dofadr[j]]),armature=r(m.dof_armature[m.jnt_dofadr[j]]))
        ds.append(q)
    base=n[:-2] if n[-2:] in("_r","_l") else n; JN=dict(trunk=("root","free"),femur=("hip","ball"),tibiotarsus=("knee","rolling_hinge"),tarsometatarsus=("ankle","hinge"),toes=("toe_base","hinge"),humerus=("shoulder","ball"),forearm=("elbow","hinge"),skull=("head","spinal"))
    nm,fam=JN.get(base,(base,"spinal")); j=dict(name=nm+(n[-2:] if base!=n else ""),child=n,parent=o["parent"],family=fam,dofs=ds,**RL)
    if base in("humerus","forearm"): j["note"]="Held still in the model."
    if base in("tibiotarsus",): j["note"]="Modelled as a plain hinge with a twist; the centre does not roll."
    if fam=="spinal" and base!="skull": j["note"]="Limits began from published ones and were widened by the authors to match film of live birds."
    joints.append(j)
wn=lambda g: (lambda n: f"{n[2:]}_{n[0]}" if n[:2] in("r_","l_") else f"neck_wrap_{re.findall(r'[0-9]+',n)[0]}")(N(O.mjOBJ_GEOM,g))
wraps=[dict(name=wn(g),segment=seg(m.geom_bodyid[g]),shape="cylinder",radius_m=r(m.geom_size[g][0]),half_length_m=r(m.geom_size[g][1]),pos_m=r(m.geom_pos[g]),quat_wxyz=r(m.geom_quat[g],8),**RL) for g in range(m.ngeom) if m.geom_type[g]==5]
osim={}; g=lambda e,t: float(e.find(".//"+t).text)
for u in ET.parse(OSIM).getroot().iter("Millard2012EquilibriumMuscle"):
    if u.get("name")[:2]=="R_": osim[u.get("name")[2:].lower()]=(g(u,"max_isometric_force"),g(u,"optimal_fiber_length"),g(u,"tendon_slack_length"),g(u,"pennation_angle_at_optimal"))
from zipfile import ZipFile; X="{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"; z=ZipFile(XLSX); W=["".join(t.text or "" for t in s.iter(X+"t")) for s in ET.fromstring(z.read("xl/sharedStrings.xml"))]; smith={}
for row in ET.fromstring(z.read("xl/worksheets/sheet1.xml")).iter(X+"row"):
    c={re.match("[A-Z]+",q.get("r"))[0]:(W[int(q.find(X+"v").text)] if q.get("t")=="s" else q.find(X+"v").text) for q in row.iter(X+"c") if q.find(X+"v") is not None}
    if c.get("A")=="Struthio camelus": smith[c["D"]]=(float(c["F"]),float(c["J"])*1e4)
FULL=dict(ic="iliotibialis cranialis",ila="iliotibialis lateralis, front part",ilp="iliotibialis lateralis, back part",fmtl="femorotibialis lateralis",fmtim="femorotibialis intermedius",fmtm="femorotibialis medialis",amb1="ambiens, first head",amb2="ambiens, second head",ilfba="iliofibularis, front part",ilfbp="iliofibularis, back part",ife="iliofemoralis externus",itca="iliotrochantericus caudalis, front part",itcp="iliotrochantericus caudalis, back part",itcr="iliotrochantericus cranialis",itm="iliotrochantericus medius",ifi="iliofemoralis internus",fclp="flexor cruris lateralis, pelvic part",fcm="flexor cruris medialis",pifml="puboischiofemorales, medial and lateral",om="obturatorius medialis",isf="ischiofemoralis",cfp="caudofemoralis, pelvic part",gl="gastrocnemius lateralis",gim="gastrocnemius intermedius",gm="gastrocnemius medialis",edl="extensor digitorum longus",tcf="tibialis cranialis, femoral head",tct="tibialis cranialis, tibial head",fdl="flexor digitorum longus",fhl="flexor hallucis longus",fp_pd3="flexor perforans et perforatus digiti III",fpd3="flexor perforatus digiti III",fpd4="flexor perforatus digiti IV",fl="fibularis longus")
DISS=dict(ic="ilitibialis cranialis",ila_ilp="iliotibialis lateralis",amb1_amb2="ambiens",fmtl="femorotibialis externus",fmtm="femorotibialis internus",ilfba_ilfbp="iliofibularis",fclp="flexor cruris lateralis",fcm="flexor cruris medialis",pifml="pubo-ischio-femoralis",om="obturatorius medialis",isf="ischiofemoralis",cfp="caudofemoralis",gl="gastrocnemius - lateral",gim="gastrocnemius - caudal",gm="gastrocnemius - medial",fdl="flexor digitorum longus",fhl="flexor hallucis longus",fp_pd3="flexor perforans et perforatus digiti III",fpd3="flexor perforatus digiti III",fpd4="flexor perforatus digiti IV",edl="extensor digitorum longus",tcf_tct="tibialis cranialis",fl="fibularis longus")
# Smith et al. 2007, metres, 70 kg bird, at mid-stance where given, else the mean; turned so that bending is positive
ARM=dict(ic=[("hip_flexion",.133)],amb1_amb2=[("hip_flexion",.076)],ilfba_ilfbp=[("hip_flexion",-.071),("knee_flexion",.106)],ila_ilp=[("hip_flexion",-.038)],cfp=[("hip_flexion",-.053)],pifml=[("hip_flexion",-.081)],fmtim=[("knee_flexion",-.054)],fmtl=[("knee_flexion",-.015)],gl=[("ankle_flexion",-.049),("knee_flexion",.009)],gim=[("ankle_flexion",-.049),("knee_flexion",.028)],gm=[("ankle_flexion",-.049),("knee_flexion",.009)],fpd3=[("ankle_flexion",-.034),("toe_flexion",.050)],fpd4=[("ankle_flexion",-.034),("toe_flexion",.050)],fp_pd3=[("ankle_flexion",-.034),("toe_flexion",.050)],fdl=[("ankle_flexion",-.024),("toe_flexion",.040)],fl=[("ankle_flexion",.026)],tcf_tct=[("ankle_flexion",.028)],edl=[("ankle_flexion",.018),("toe_flexion",-.010)])
key=lambda T,b: next((v for k,v in T.items() if b==k or b in k.split("_") and "_" in k and k!="fp_pd3"),None)
mus=[]; tend={}; authors={}
for u in sorted(range(m.nu),key=lambda u:m.actuator_trnid[u][0]):
    t=int(m.actuator_trnid[u][0]); a=m.actuator(u).name; tn=m.tendon(t).name; path=[]
    for k in range(m.tendon_adr[t],m.tendon_adr[t]+m.tendon_num[t]):
        w=m.wrap_objid[k]
        if m.wrap_type[k]==mujoco.mjtWrap.mjWRAP_SITE: path.append(dict(segment=seg(m.site_bodyid[w]),pos_m=r(m.site_pos[w])))
        else:
            e=dict(wrap=wn(w)); q=int(m.wrap_prm[k])
            if q>=0: e.update(side_segment=seg(m.site_bodyid[q]),side_pos_m=r(m.site_pos[q]))
            path.append(e)
    F=float(m.actuator_gainprm[u][2]); sim=dict(gain=r(m.actuator_gainprm[u][:9]),bias=r(m.actuator_biasprm[u][:9]),activation=r(m.actuator_dynprm[u][:3]),length_range_m=r(m.actuator_lengthrange[u],4))
    if a[:2] in("r_","l_"):
        b,s=a[2:],a[0]; f,L0,LT,pen=osim[b]; sim["gain"][2]=sim["bias"][2]=r(f,2)
        o=dict(name=f"{b}_{s}",anatomical_name=FULL[b],side=s,path=path,peak_force_N=dict(v=r(f,1),src="ostrich2016",note=f"OstrichRL uses {F:.0f} N, raised by {F-f:.0f} N."),fibre_length_m=dict(v=L0,src="ostrich2016"),tendon_slack_m=dict(v=LT,src="ostrich2016"),pennation_deg=dict(v=r(np.degrees(pen),1),src="ostrich2016"),**RL,sim=sim)
        if b in DISS: o["pcsa_cm2"]=dict(v=r(smith[DISS[b]][1],1),src="bishop2021amniotes",how="measured",note="Dissected birds averaging 105 kg (Smith et al. 2006 through the 45-species table); this body is 78.6 kg.")
        for q,v in(key(ARM,b) or []): o.setdefault("lever_arms",[]).append(dict(dof=f"{q}_{s}",arm_m=v,src="smith2007",how="scaled",specimen="smith2007",note="Tendon travel on dead young birds, scaled by the authors to 70 kg. Mid-stance value, or the mean where none is given."))
        authors[o["name"]]=F
    else:
        ys=np.mean([d.site_xpos[m.wrap_objid[k]][1] for k in range(m.tendon_adr[t],m.tendon_adr[t]+m.tendon_num[t]) if m.wrap_type[k]==mujoco.mjtWrap.mjWRAP_SITE][-1:])
        nm="neck_"+re.sub(r"tendon_|_?(left|right)","",tn); nm=dict(neck_front="neck_long_front",neck_back="neck_long_back").get(nm,nm); s="l" if ys>.008 else "r" if ys<-.008 else None; sim["note"]=f"{F:.0f} N is one round number the authors gave every {'long' if F>1500 else 'short'} neck muscle to make the simulation work; it is not anatomy."
        o=dict(name=nm+("_"+s if s else ""),path=path,**RL,sim=sim)
        if s: o["side"]=s
    mus.append(o); tend[o["name"]]=t
shapes=[]
for k,v in DISS.items():
    for s in "rl": shapes.append(dict(name=v.replace("ilitib","iliotib")+"_"+s,side=s,mass_kg=smith[v][0],cables=[f"{x}_{s}" for x in(k.split("_") if k!="fp_pd3" else [k])],src="bishop2021amniotes",how="measured",specimen="smith2006"))
q=np.load(glob.glob(os.path.join(D,"..","..","mocap","ostrich","qpos","0101.npy"))[0])[190]
stand={nm:r((np.degrees(q[j]) if m.jnt_type[j]==3 else q[j]+(m.body_pos[1][2] if j==2 else 0))*g,4) for j,(nm,g) in SGN.items() if j not in(0,1,5)}
mid={f"{k}_{s}":v for s in "rl" for k,v in(("hip_flexion",23),("knee_flexion",70),("ankle_flexion",45),("toe_flexion",35))}
S=dict(format="musclelab-anatomy",version=1,species="ostrich",latin="Struthio camelus",group="bird",skeleton="internal",licence="Body, bones and muscle paths rearranged from OstrichRL, MIT, copyright 2021 Vittorio La Barbera and Fabio Pardo; the notice is in LICENSE beside this file. Leg muscle settings from Rankin et al., CC0. Muscle weights and cross-sections from Bishop et al. 2021, CC BY 4.0",
 reference_body=dict(mass_kg=r(m.body_subtreemass[1],2),note="Sum of the segments, the same total as the OpenSim model it came from. The neck, head and wing bones were scanned from another bird, a 96.5 kg male."),frame=dict(forward=[1,0,0],left=[0,1,0],up=[0,0,1]),
 conventions="All joint values zero: legs straight down, which no ostrich can do standing. Use the pose `stand`. Positive bends: hip flexion takes the thigh forward, ankle flexion takes the toes up towards the shin, toe flexion curls them down, neck flexion tips the neck forward and down. Positive neck sideways is towards the right. Outward twist and abduction are positive away from the middle. Lever arms are positive when the muscle bends the joint. Neck vertebrae count upwards from the trunk.",
 specimens=dict(smith2006=dict(mass_kg=105,note="Mean of the dissected ostriches of Smith et al. 2006, as given in the 45-species table"),smith2007=dict(mass_kg=70,note="Six birds of 24 to 28 weeks, 53 to 75 kg, scaled by the authors to 70 kg")),
 gaps=["Neck muscle strength, fibre length, tendon length and pennation: the authors dissected them but the open files hold only one round force for all, kept under `sim`.","No muscles of the wing, trunk, jaw or tail.","Wings do not move; shoulder and elbow have no limits.","The back is one block with the pelvis and ribcage; the tail is not separate.","The two toes move as one piece, at their base only.","Some tendon lengths come from the older leg model and do not fit these paths; each is noted on its muscle.","Lever arms against Smith et al. 2007: most agree in direction, but digital flexors at the toe base are about half the measured value, fibularis longus pulls the ankle the opposite way, and femorotibialis lateralis at the knee is three times the measured value. Both numbers are kept on each muscle.","Several calf, toe and shin lines cross the ankle when it is bent far; noted on each muscle.","Weights of dissected muscles belong to a bird of 105 kg; scale before use.","Five small hip muscles and part of femorotibialis have no dissected weight here, because the two papers divide and name them differently.","Leg bones, neck bones and segment weights come from at least two birds."],
 missing_muscles=["wing muscles","breast muscles","back and belly muscles","tail muscles","jaw muscles","popliteus","pectineus"],segments=segs,joints=joints,wraps=wraps,muscles=mus,muscle_shapes=shapes,
 poses=dict(stand=dict(values=stand,src="ostrichrl",how="measured",note="One still moment, both feet down, from the authors' motion capture (clip 0101, frame 190). Degrees; `root_z` in metres"),mid_stance=dict(values=mid,src="smith2007",how="derived",note="Joint angles Smith et al. 2007 give for mid-stance, turned into this file's zero: hip 67, knee 110, ankle 135, toe base 235. The toe angle's zero is read as a right angle, 270")))
# bones: weld is done by the simulator's reader; thin each to about the human density and measure what was lost
from from_scans import outer,weld,skin,tidy,deviation,write,BLENDER
FACES=dict(pelvis=6000,ribcage=8000,femur=2400,tibiotarsus=2000,tarsometatarsus=1600,vertebra=2000,head=8000,humerus=1000,radius=500,ulna=500,hand=1000,phalanx=500,thumb=500); by={s["name"]:s for s in segs}
def bone(g):
    k=m.geom_dataid[g]; n=m.mesh(k).name; b=m.geom_bodyid[g]; a,c=m.mesh_vertadr[k],m.mesh_vertnum[k]; fa,fc=m.mesh_faceadr[k],m.mesh_facenum[k]; R=np.zeros(9); mujoco.mju_quat2Mat(R,m.geom_quat[g]); V=m.mesh_vert[a:a+c].astype(float)@R.reshape(3,3).T+m.geom_pos[g]; F=m.mesh_face[fa:fa+fc].astype(np.int64)
    sn=seg(b); bone=re.sub(r"^[rl]_","",n); num=re.findall(r"\d+$",bone); want=FACES[re.sub(r"\d+$","",bone)]; new=("skull" if bone=="head" else "neck_"+num[0] if "vertebra" in bone else bone)+(sn[-2:] if sn[-2:] in("_r","_l") else "")
    if KEEP: return new,sn,None
    whole=len(F); V0,F0=weld(V*1000,F); V,F,_,_=outer(V0,F0); A,B=skin(V0,F0) if "vertebra" in bone or bone=="head" else (V,F)   # scans again: drop what lies inside the bone
    K=[int(want*k) for k in(1,1.5,2,3,4)]   # the smallest that stays within 1 mm
    with tempfile.TemporaryDirectory() as T:
        np.savez(T+"/i.npz",v=A,f=B); subprocess.run([BLENDER,"-b","--factory-startup","-P",H+"/decimate_blender.py","--",T+"/i.npz",T+"/o.npz",*map(str,K)],check=True,capture_output=True); Z=dict(np.load(T+"/o.npz"))
    for k in K:
        v,f=tidy(Z[f"v{k}"],Z[f"f{k}"].astype(np.int64)); e=deviation(V,F,v,f,np.random.default_rng(0))
        if max(e["p95"],e["back_p95"])<=1: break
    row=(new,whole,len(f),round(max(e["p95"],e["back_p95"]),2),round(max(e["max"],e["back_max"]),2))
    write(f"{OUT}/meshes/{new}.ply",v/1000,f,"OstrichRL, MIT, copyright 2021 La Barbera and Pardo, thinned"); return new,sn,row
from concurrent.futures import ThreadPoolExecutor
with ThreadPoolExecutor(4) as x: done=list(x.map(bone,[g for g in range(m.ngeom) if m.geom_type[g]==7]))
for new,sn,_ in done: by[sn].setdefault("meshes",[]).append(f"meshes/{new}.ply")
dev=[x[2] for x in done if x[2]]
if dev: print("bones: name, faces before, after, 95% within mm, worst mm"); [print("  ",*x) for x in sorted(dev,key=lambda x:-x[4])[:12]]; print("   largest",max(x[3] for x in dev),max(x[4] for x in dev))
# lever arms of this body in the mid-stance pose, and the same body as the original?
M=build(S); e=mujoco.MjData(M); names=[M.joint(j).name for j in range(M.njnt)]; adr={n:i for i,n in enumerate(names)}
def setq(P): e.qpos[:]=0; [e.qpos.__setitem__(adr[k],v if k=="root_z" else np.radians(v)) for k,v in P.items()]
def L(P,j=None,h=0):
    setq(P)
    if j is not None: e.qpos[j]+=h
    mujoco.mj_fwdPosition(M,e); return e.ten_length.copy()
for j in range(6,M.njnt):
    pose="mid_stance" if not names[j].startswith(("neck","head")) else "stand"; P=S["poses"][pose]["values"]; A=-(L(P,j,1e-4)-L(P,j,-1e-4))/2e-4
    for i,u in enumerate(mus):
        if abs(A[i])>1e-3: u.setdefault("lever_arms",[]).append(dict(dof=names[j],arm_m=r(A[i],4),pose=pose,src="musclelab",how="derived"))
# do the older model's tendon lengths fit these paths? and does any line jump to the other side of the ankle?
x=L(S["poses"]["mid_stance"]["values"]); odd=[]; slip=[]
for i,u in enumerate(mus):
    if "fibre_length_m" not in u: continue
    q=(x[i]-u["tendon_slack_m"]["v"])/np.cos(np.radians(u["pennation_deg"]["v"]))/u["fibre_length_m"]["v"]
    if not .5<=q<=1.6: u["tendon_slack_m"]["note"]=f"Does not fit this path: at mid-stance the fibres would be at {q:.1f} times their best length. Set it anew before using it."; odd.append(u["name"])
    j=adr["ankle_flexion_"+u["side"]]; v=[]
    for a in range(0,133,4): P=dict(S["poses"]["mid_stance"]["values"]); P["ankle_flexion_"+u["side"]]=a; v.append(-(L(P,j,1e-4)[i]-L(P,j,-1e-4)[i])/2e-4)
    k=[4*n for n in range(1,len(v)) if v[n]*v[n-1]<0 and max(map(abs,v))>.01]
    if k: u["note"]=f"With the ankle bent past about {k[0]} degrees this line crosses to the other side of the joint and pulls the wrong way."; slip.append((u["name"],k[0]))
print("tendon length does not fit:",odd); print("crosses the ankle:",slip)
rng=np.random.default_rng(0); worst=dict(position_m=0,length_m=0)
for _ in range(40):
    d.qpos[:]=0
    for j in range(6,m.njnt): lo,hi=m.jnt_range[j]; d.qpos[j]=lo+rng.random()*(hi-lo)
    for j,(n,g) in SGN.items(): e.qpos[adr[n]]=d.qpos[j]*g
    e.qpos[2]+=m.body_pos[1][2]; mujoco.mj_kinematics(m,d); mujoco.mj_fwdPosition(m,d); mujoco.mj_fwdPosition(M,e)
    worst["position_m"]=max(worst["position_m"],max(abs(e.xpos[M.body(seg(i)).id]-d.xpos[i]).max() for i in range(1,m.nbody))); worst["length_m"]=max(worst["length_m"],max(abs(e.ten_length[i]-d.ten_length[tend[u["name"]]]) for i,u in enumerate(mus)))
print("against the original, 40 poses:",worst,"mass",M.body_mass.sum(),m.body_mass.sum())
if max(worst.values())>1e-4: sys.exit("DIFFERENT BODY")
save(S,OUT+"/species.json"); open(OUT+"/LICENSE","w",newline="\n").write(open(os.path.join(D,"..","..","..","..","LICENSE"),encoding="utf8").read())
print(len(segs),"segments",len(joints),"joints",len(mus),"muscles")
