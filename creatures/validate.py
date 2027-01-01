"""Is every body sound? The same questions for each, answered from its own physics model, and one line of verdict a question.
python creatures/validate.py                 all: the game's human, Four-armed man, and the mixed bodies of the Lab
python creatures/validate.py human four_arms 1 3
  parts     can any two parts that are not neighbours pass through each other with nothing in the physics to stop them?
  thrash    floating free, its muscles pull at random: how deep do parts really go into each other?
  muscles   does every muscle move a joint, and can every limb joint be pulled both ways?
  sides     do left and right weigh the same and pull as hard?
  rest      does it stand within its joints' limits, both feet down and its weight over them?"""
import sys,os,re,json,collections
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=HERE+"/.."; sys.path[:0]=[HERE]
import numpy as np, mujoco
LAB=[1,2,3,4,6,7,11,13,14,15,16,18,20]          # the turtle (8) is paused
DEEP=.02
class Rig: pass
def game(folder):
    r=Rig(); m=r.m=mujoco.MjModel.from_binary_path(folder+"/demon.mjb"); D=json.load(open(folder+"/demon.json")); q=m.qpos0.copy(); m.opt.timestep=.002; m.dof_armature[3:6]=np.maximum(m.dof_armature[3:6],.15)
    for n,v in zip(D["joints"],D["stand"]): q[m.joint(n).qposadr[0]]=v
    for e in range(m.neq):
        j,k,c=m.eq_obj1id[e],m.eq_obj2id[e],m.eq_data[e]; u=q[k]-m.qpos0[k] if k>=0 else 0.; q[j]=m.qpos0[j]+c[0]+u*(c[1]+u*(c[2]+u*(c[3]+u*c[4])))
    r.q=q; r.shapes=[g for g in range(m.ngeom) if m.geom_group[g]==4 and m.geom_bodyid[g]>0]
    K=(("humerus","upper arm"),("ulna","forearm"),("radius","forearm"),("femur","thigh"),("tibia","shin"),("talus","foot"),("calcn","foot"),("toes","foot"),("patella","thigh"),("head","head"),("torso","trunk"),("pelvis","trunk"),("sacrum","trunk"),("lumbar","trunk"),("cerv","neck"),("clavicle","trunk"),("scapula","trunk"))
    def part(b):
        n=m.body(b).name; low="second " if n.startswith("low_") else ""; s={"_l":"left ","_r":"right "}.get(n[-2:],""); n=n.replace("low_","")
        for k,t in K:
            if n.startswith(k): return (s if t not in ("trunk","head","neck") else "")+(low if t not in ("trunk","head","neck") else "")+t
        return s+low+"hand" if s and re.search("mc|ph|thumb|lunate|scaphoid|pisiform|triquet|capitate|trapez|hamate|carp",n) else "trunk"
    r.part=part; r.pull=m.actuator_gainprm[:,2].copy(); r.name=lambda i: m.actuator(i).name
    def lever(d): x=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(x,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); return x
    r.lever=lever; r.feet=[g for g in range(m.ngeom) if re.match("(foot_col|bofoot_col)",m.geom(g).name)]; return r
def lab(n):
    import drive,drive_touch; r=Rig(); D=drive.pack(n); m=r.m=drive.model(D); r.title=D["name"]; q=m.qpos0.copy(); r.q=q; r.shapes=[g for g in range(m.ngeom) if m.geom(g).name.startswith("c")]; r.part=lambda b: drive_touch.title(D,int(m.body(b).name[1:])) if b>0 else "floor"
    r.pull=np.array([D["muscles"][a]["force"] for a in D["keep"]]); r.name=lambda i: D["muscles"][D["keep"][i]]["side"]+" "+D["muscles"][D["keep"][i]]["name"]; t=[m.tendon(f"t{a}").id for a in D["keep"]]
    def lever(d): x=np.zeros((m.ntendon,m.nv)); x[:]=d.ten_J.reshape(m.ntendon,m.nv) if d.ten_J.size==m.ntendon*m.nv else sparse(m,d); return x[t]
    def sparse(m,d): x=np.zeros((m.ntendon,m.nv)); a=(m if hasattr(m,"ten_J_rownnz") else d); mujoco.mju_sparse2dense(x,d.ten_J,a.ten_J_rownnz,a.ten_J_rowadr,a.ten_J_colind); return x
    r.lever=lever; r.feet=[g for g in range(m.ngeom) if m.geom(g).name.startswith("g")]; return r
def check(key):
    r=game(ROOT+"/godot/data") if key=="human" else game(ROOT+"/godot/bodies/"+key) if not key.isdigit() else lab(int(key)); m=r.m; d=mujoco.MjData(m); o={}; bad=[]
    d.qpos[:]=r.q; mujoco.mj_forward(m,d); P={g:r.part(m.geom_bodyid[g]) for g in r.shapes}; have={frozenset(x) for x in zip(m.pair_geom1.tolist(),m.pair_geom2.tolist())}
    near=lambda a,b: np.linalg.norm(d.geom_xpos[a]-d.geom_xpos[b])<m.geom_rbound[a]+m.geom_rbound[b]
    gap=lambda a,b: mujoco.mj_geomDistance(m,d,a,b,.02,None) if near(a,b) else .02
    up=lambda b: r.part(m.body_parentid[b]); touch=set()          # neighbours: parts one joint apart
    for b in range(1,m.nbody): touch.add(frozenset((r.part(b),up(b))))
    soft=lambda p: p.startswith(("trunk","head","neck","chest","pelvis","lower","lum","jaw","tail")) or p.endswith("shoulder blade")          # pieces of one back and neck fold into each other, as flesh does: not counted
    C=[(a,b) for i,a in enumerate(r.shapes) for b in r.shapes[i+1:] if P[a]!=P[b] and frozenset((P[a],P[b])) not in touch and not (soft(P[a]) and soft(P[b]))]; rest={c:gap(*c) for c in C}; free=[c for c in C if rest[c]>0]
    T=collections.defaultdict(lambda:[0,0]); 
    for c in free: x=T[tuple(sorted((P[c[0]],P[c[1]])))]; x[0]+=1; x[1]+=frozenset(c) in have
    o["parts"]=sorted(k for k,x in T.items() if x[1]==0); o["pairs"]=(sum(x[1]>0 for x in T.values()),len(T))
    # thrash
    W=collections.defaultdict(float); rng=np.random.default_rng(5); top=0; m.opt.gravity[:]=0; keep=d.qpos.copy(); blew=0; n=0; t=collections.Counter()
    for k in range(6):
        mujoco.mj_resetData(m,d); d.qpos[:]=r.q; d.qpos[2]+=5; mujoco.mj_forward(m,d); f=0
        for i in range(1000):
            if i%150==0: f=r.pull*(rng.random(len(r.pull))<.25)*rng.uniform(0,.6,len(r.pull))
            if i%2==0: d.qfrc_applied[:]=0; J=r.lever(d); d.qfrc_applied[:]=-(J.T@np.abs(f)); d.qfrc_applied[:6]=0
            mujoco.mj_step(m,d)
            if not np.isfinite(d.qpos).all() or d.warning.number.any(): blew+=1; break
            if i%20==19:
                n+=1; seen=set()
                for c in free:
                    if near(*c):
                        x=-gap(*c)
                        if x>DEEP: k_=tuple(sorted((P[c[0]],P[c[1]]))); W[k_]=max(W[k_],x); seen.add(k_)
                t.update(seen)
    o["thrash"]=sorted(((k,x,t[k]/max(1,n)) for k,x in W.items()),key=lambda z:-z[2]); o["blew"]=blew
    # muscles
    mujoco.mj_resetData(m,d); d.qpos[:]=r.q; mujoco.mj_forward(m,d); J=r.lever(d); J[:,:6]=0; o["idle"]=[r.name(i) for i in range(len(J)) if np.abs(J[i]).max()<1e-4]; tq=J*r.pull[:,None]; one=[]
    follow=set(m.eq_obj1id.tolist())
    for j in range(m.njnt):
        if j in follow or m.jnt_type[j]!=3 or "scap" in m.joint(j).name or "clavic" in m.joint(j).name or m.jnt_dofadr[j]<6 or m.body(m.jnt_bodyid[j]).name.startswith(("lumbar","cerv","clavicle","scapula","Abd","patella")): continue
        v=m.jnt_dofadr[j]; a,b=np.clip(tq[:,v],0,None).sum(),-np.clip(tq[:,v],None,0).sum(); 
        if max(a,b)>1 and min(a,b)<.03*max(a,b): one.append(f"{r.part(m.jnt_bodyid[j])} ({m.joint(j).name})")
    o["one way"]=one; o["count"]=len(J)
    # sides
    S=collections.defaultdict(lambda:[0.,0.])
    for b in range(1,m.nbody):
        p=r.part(b)
        for i,s in enumerate(("left ","right ")):
            if p.startswith(s): S[p[len(s):]][i]+=m.body_mass[b]
    o["sides"]=[f"{k} {x[0]:.2f}/{x[1]:.2f} kg" for k,x in S.items() if abs(x[0]-x[1])>.1*max(x)]
    # rest
    out=[m.joint(j).name for j in range(m.njnt) if m.jnt_limited[j] and m.jnt_type[j]>=2 and not m.jnt_range[j][0]-.02<=r.q[m.jnt_qposadr[j]]<=m.jnt_range[j][1]+.02]
    F=[]          # the outline of what stands on the floor, its thickness included
    for g in r.feet:
        for e in ((-1,1) if m.geom_type[g]==3 else (0,)):
            c=d.geom_xpos[g]+e*m.geom_size[g][1]*d.geom_xmat[g].reshape(3,3)[:,2]; F+=[(*(c[:2]+m.geom_size[g][0]*np.array([np.cos(a),np.sin(a)])),c[2]-m.geom_size[g][0]) for a in np.arange(8)*np.pi/4]
    F=np.array(F); z=F[:,2]; low=F[z<z.min()+.03]; from_=d.subtree_com[0][:2]
    from scipy.spatial import ConvexHull
    try: h=ConvexHull(low[:,:2]); off=float(max(0,(h.equations[:,:2]@from_+h.equations[:,2]).max()))
    except Exception: off=float(np.linalg.norm(low[:,:2].mean(0)-from_))
    o["limits"]=out; o["off"]=off; o["mass"]=float(m.body_mass.sum()); o["name"]=getattr(r,"title",{"human":"Human","four_arms":"Four-armed man (game)"}.get(key,key)); return key,o
def safe(k):
    try: return check(k)
    except Exception as e: import traceback; return k,dict(error=f"{type(e).__name__}: {e}",where=traceback.format_exc().splitlines()[-3].strip())
if __name__=="__main__":
    from multiprocessing import Pool; K=sys.argv[1:] or ["human","four_arms"]+[str(n) for n in LAB]; R={}
    with Pool(min(8,len(K))) as p_:
        for k,o in p_.imap(safe,K,chunksize=1):
            R[k]=o
            if "error" in o: print(f"\n== {k}: could not be checked: {o['error']} ({o['where']})",flush=True); continue
            f=lambda b: "ok  " if b else "BAD "; w=[x for x in o["thrash"] if x[2]>.02]
            print(f"\n== {k} {o['name']}, {o['mass']:.0f} kg, {o['count']} muscles")
            print("  "+f(not o["parts"])+f"parts    {o['pairs'][0]} of {o['pairs'][1]} pairs of parts stop each other"+("; nothing stops: "+", ".join(sorted({" - ".join(sorted(y.replace("left ","").replace("right ","") for y in x)) for x in o["parts"]})) if o["parts"] else ""))
            print("  "+f(not w and not o["blew"])+"thrash   "+("; ".join(f"{a} in {b} {x*100:.0f} cm, {t*100:.0f}% of the time" for (a,b),x,t in w[:5]) or "nothing deeper than 2 cm for long")+(f"; BLEW UP in {o['blew']} of 6" if o["blew"] else ""))
            print("  "+f(not o["idle"] and not o["one way"])+"muscles  "+(f"move nothing: {', '.join(o['idle'][:5])} ({len(o['idle'])})" if o["idle"] else "all pull")+(f"; only one way: {', '.join(o['one way'][:6])} ({len(o['one way'])})" if o["one way"] else ""))
            print("  "+f(not o["sides"])+"sides    "+(", ".join(o["sides"][:6]) or "match")); print("  "+f(not o["limits"] and o["off"]<.02)+f"rest     weight {o['off']*100:.0f} cm outside the feet"+(f"; beyond its limits: {', '.join(o['limits'][:5])}" if o["limits"] else ""),flush=True)
    json.dump(R,open(ROOT+"/godot/tmp/validate.json","w"),default=float,indent=1)
