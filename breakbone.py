"""Break a bone mid-shaft. The body is split in two; the halves are joined by a loose joint that can bend, twist and
override (slide past itself up to 5 cm), held only by weak soft tissue. Every muscle keeps its attachments, so the ones that
cross the break fold and shorten the limb by themselves."""
import copy; from lxml import etree as ET; from muscle_pose import *
def model(bone=None,at=None,up=1):
    s=myo_sim.load_spec("myofullbody")
    for j in s.joints:
        if j.name=="root": s.delete(j); break
    for k in list(s.keys): s.delete(k)
    s.compile(); x=ET.fromstring(s.to_xml())
    if bone:
        b=x.find(f".//body[@name='{bone}']"); y=at[1]; n=ET.Element("body",name=bone+"_dist"); num=lambda e:[float(v) for v in (e.get("pos") or "0 0 0").split()]
        I=b.find("inertial"); M=float(I.get("mass")); com=num(I); di=[float(v) for v in I.get("diaginertia").split()]
        J=copy.deepcopy(I)
        for e,cy in ((I,com[1]*.5),(J,com[1]*1.5)): e.set("mass",str(M/2)); e.set("pos",f"{com[0]} {cy} {com[2]}"); e.set("diaginertia"," ".join(str(v/4) for v in di))
        n.append(J); P=" ".join(map(str,at))
        for nm,ax in (("a","1 0 0"),("b","0 0 1"),("c","0 1 0")): ET.SubElement(n,"joint",name=f"break_{nm}",type="hinge",pos=P,axis=ax,range="-1.2 1.2" if nm!="c" else "-.7 .7",limited="true",damping="1.2",stiffness="4",armature=".001")
        ET.SubElement(n,"joint",name="break_slide",type="slide",axis="0 1 0",range="0 .05",limited="true",damping="60",stiffness="300",armature=".01")
        for e in list(b):
            if e.tag=="body" or (e.tag in("geom","site") and num(e)[1]<y and e.get("type")!="mesh"): b.remove(e); n.append(e)
        b.append(n)
    m=mujoco.MjModel.from_xml_string(ET.tostring(x).decode()); m.geom_contype[:]=0; m.geom_conaffinity[:]=0; return m
if __name__=="__main__":
    for tag,args in (("intact",{}),("broken",dict(bone="femur_r",at=(0,-.2,.01)))):
        m=model(**args); c=MusclePose(m,kp=120); jn=[mujoco.mj_id2name(m,3,j) for j in c.ind]; c.loose=np.array([n.startswith("break") for n in jn]); prev=target(c,{}); c.d.qpos[:]=c.full(prev)[0]
        c.d.qpos[c.ind]=np.where(c.loose,0,c.d.qpos[c.ind]); prev[c.loose]=0; mujoco.mj_forward(m,c.d); f=lambda: np.linalg.norm(c.d.xpos[mujoco.mj_name2id(m,1,"tibia_r")]-c.d.xpos[mujoco.mj_name2id(m,1,"femur_r")])*100; L0=f(); print(tag,"nv",m.nv,"thigh cm",round(L0,1))
        for pn in ("Rest","High kick","Seated"):
            q=target(c,dict(POSES)[pn]); q[c.loose]=0
            for k in range(180):
                x=min(1,k*c.dt/.9); s=x**3*(10-15*x+6*x*x); c.tick(prev+(q-prev)*s,(q-prev)*(30*x**2-60*x**3+30*x**4)/.9,(q-prev)*(60*x-180*x**2+120*x**3)/.81)
            e=np.degrees(np.abs(c.d.qpos[c.ind]-q)); br={jn[i]:round(float(c.d.qpos[c.ind[i]]*(100 if "slide" in jn[i] else 57.3)),1) for i in np.where(c.loose)[0]}
            k=[i for i,x in enumerate(jn) if x.startswith(("hip","knee","ankle")) and x.endswith("_r")]; o=[i for i,x in enumerate(jn) if not x.startswith("break") and not any(z in x for z in("mcp","pm","md","mp_","ip_","cmc","mtp")) and i not in k]
            print(" ",pn,"right leg off target",{jn[i]:round(e[i]) for i in k},"| rest of body max",e[o].max().round(1),"| thigh",round(f(),1),"cm",br); prev=q
