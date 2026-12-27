"""Run each scenario and write the viewer's data files."""
import json, os, re, sys, pickle, imageio.v3 as iio
from muscle_pose import *
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import fast_simplification as fs, attach
from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
OUT="site"; os.makedirs(OUT,exist_ok=True); FPS=20; T=.9; HOLD=.9; LIMP=2.6
AN=mujoco.mjtObj.mjOBJ_ACTUATOR
def geom_mesh(m,g):
    me=m.geom_dataid[g]; a,n=m.mesh_vertadr[me],m.mesh_vertnum[me]; f,k=m.mesh_faceadr[me],m.mesh_facenum[me]
    v=m.mesh_vert[a:a+n].astype(float); F=m.mesh_face[f:f+k].copy()
    R=np.zeros(9); mujoco.mju_quat2Mat(R,m.geom_quat[g]); return v@R.reshape(3,3).T+m.geom_pos[g],F
def weld(v,F):
    _,ix,inv=np.unique(np.round(v,5),axis=0,return_index=True,return_inverse=True); v=v[ix]; F=inv.ravel()[F]
    return v,F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
def normals(v,F):
    n=np.zeros_like(v)                              # weighted by corner angle, so thin slivers don't tilt the result
    for k in range(3):
        a,b,c=v[F[:,k]],v[F[:,(k+1)%3]],v[F[:,(k+2)%3]]; u,w=b-a,c-a; x=np.cross(u,w); l=np.linalg.norm(x,axis=1)
        np.add.at(n,F[:,k],x/(l[:,None]+1e-20)*np.arctan2(l,(u*w).sum(1))[:,None])
    return n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-20)
def bones(m):
    G=[]
    for k,f in attach.FIT.items():
        v,F=weld(f["V"],f["F"]); G.append((f["b"],k,v,F))
    rng=np.random.default_rng(1); h=rng.normal(size=(96,3)); h/=np.linalg.norm(h,axis=1,keepdims=True)
    V=[];I=[];L=[];X=[];nv=ni=0
    for b,name,v0,F0 in G:
        v,F=v0,F0; n=normals(v,F)
        sc=rs.EmbreeScene(); off=0; vs=[];fs_=[]
        for bb,_,vv,FF in G:
            if bb==b: vs.append(vv); fs_.append(FF+off); off+=len(vv)
        TriangleMesh(sc,np.concatenate(vs).astype(np.float32),np.concatenate(fs_).astype(np.int32))
        def cast(o,D,far):
            t=sc.run(o.astype(np.float32),D.astype(np.float32),query="DISTANCE"); return np.minimum(t,far)
        ao=np.zeros(len(v)); w=np.zeros(len(v)); th=np.zeros(len(v)); far=.045
        for q in h:
            D=np.where((n@q)[:,None]<0,-q,q); c=np.abs(n@q); t=cast(v+n*8e-4,D,far); ao+=c*(t/far)**.6; w+=c
            th+=c*cast(v-n*6e-4,-D,.03)/.03
        q=lambda a:np.nan_to_num(np.clip(a/np.maximum(w,1e-9),0,1),nan=1.)*127; n=np.nan_to_num(n); V.append(v);I.append(F);X.append(np.c_[n*127,q(ao),q(th)])
        L.append(dict(b=b,n=name,v=[nv,len(v)],f=[ni,len(F)])); nv+=len(v);ni+=len(F)
    x=np.concatenate(X); print("ao",np.percentile(x[:,3]/127,[5,50,95]).round(2),"thickness",np.percentile(x[:,4]/127,[5,50,95]).round(2))
    x.round().astype("i1").tofile(f"{OUT}/bones-n.bin"); return np.concatenate(V),np.concatenate(I),L
def resample(p,K):
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    t=np.linspace(0,s[-1],K); return np.stack([np.interp(t,s,p[:,k]) for k in range(3)],1)
EXT={}; KEEP=None
def paths(m,d,K):
    out=[]
    for i in range(m.nu):
        t=m.actuator_trnid[i,0]; a,n=d.ten_wrapadr[t],d.ten_wrapnum[t]
        p=d.wrap_xpos.reshape(-1,3)[a:a+n]; w=lambda k:[EXT[i,k][1]@d.xmat[EXT[i,k][0]].reshape(3,3).T+d.xpos[EXT[i,k][0]]] if (i,k) in EXT else []
        out.append(resample(np.array(w(0)+list(p)+w(1)),K[i]))
    return np.concatenate(out)
def extlen(m): return np.array([sum(EXT[i,k][2] for k in(0,1) if (i,k) in EXT) for i in range(m.nu)])
def halves():
    f=attach.FIT["femur_r"]; v,F=weld(f["V"],f["F"])
    for _ in range(3):                                   # finer triangles near the break, for a ragged edge
        near=np.abs(v[F].mean(1)[:,1]+.2)<.035; A=F[near]; e=np.sort(np.r_[A[:,[0,1]],A[:,[1,2]],A[:,[2,0]]],1); u,inv=np.unique(e,axis=0,return_inverse=True); inv=inv.ravel(); mid=len(v)+inv; n=len(A); a,b,c_=mid[:n],mid[n:2*n],mid[2*n:]
        v=np.r_[v,v[u].mean(1)]; F=np.r_[F[~near],np.c_[A[:,0],a,c_],np.c_[A[:,1],b,a],np.c_[A[:,2],c_,b],np.c_[a,b,c_]]
    q=v[F].mean(1); ax=v[np.abs(v[:,1]+.2)<.02].mean(0); th=np.arctan2(q[:,2]-ax[2],q[:,0]-ax[0]); cut=-.2+.011*np.sin(2*th+.6)+.006*np.sin(5*th)+.003*np.sin(11*th); out=[]
    for lo in (False,True):
        G=F[(q[:,1]<cut)==lo]; E_=np.r_[G[:,[0,1]],G[:,[1,2]],G[:,[2,0]]]; k=E_[:,0]*10**7+E_[:,1]; rk=E_[:,1]*10**7+E_[:,0]; B=E_[~np.isin(k,rk)]; B=B[np.abs(v[B].mean(1)[:,1]+.2)<.03]
        ctr=v[B.ravel()].mean(0)+np.array([0,.006 if not lo else -.006,0]); ring=np.unique(B); w=np.r_[v,v[ring],[ctr]]; ix={r:len(v)+i for i,r in enumerate(ring)}; cap=np.array([[ix[b],ix[a],len(w)-1] for a,b in B]); G=np.r_[G,cap]; us,inv=np.unique(G,return_inverse=True); out.append((w[us],inv.reshape(-1,3),np.isin(us,np.r_[[ix[r] for r in ring],len(w)-1])))
    return out
def run(name,load=0,off=(),skip=(),seize=(),snap_bone=False):
    if snap_bone:
        import breakbone; m=breakbone.model("femur_r",at=(0,-.2,.01)); ref0=build(); bn=lambda mm,i: mujoco.mj_id2name(mm,1,i); order_=[mujoco.mj_name2id(m,1,bn(ref0,i)) for i in range(ref0.nbody)]+[mujoco.mj_name2id(m,1,"femur_r_dist")]
        keep=attach.FIT; h=halves(); fit={k:dict(f,b=mujoco.mj_name2id(m,1,bn(ref0,f["b"]))) for k,f in keep.items() if k!="femur_r"}; fit["u"]=dict(b=mujoco.mj_name2id(m,1,"femur_r"),V=h[0][0],F=h[0][1]); fit["d"]=dict(b=mujoco.mj_name2id(m,1,"femur_r_dist"),V=h[1][0],F=h[1][1]); attach.FIT=fit
    else: m=build(load); order_=list(range(m.nbody))
    c=MusclePose(m,kp=120); names=[mujoco.mj_id2name(m,AN,i) for i in range(m.nu)]
    c.disabled=np.array([any(re.match(o,n) for o in off) for n in names])
    c.seized=np.array([any(re.match(o,n) for o in seize) for n in names]); jn=[mujoco.mj_id2name(m,3,j) for j in c.ind]; c.loose=np.array([x.startswith("break") for x in jn])
    tgt=lambda p:np.where(c.loose,0,target(c,p))
    q0=tgt({}); c.d.qpos[:]=c.full(q0)[0]; mujoco.mj_forward(m,c.d)
    EXT.clear(); EXT.update(attach.extensions(m,c.d.qpos.copy()))
    if snap_bone: attach.FIT=keep
    K=KEEP if KEEP is not None else np.clip(np.ceil((c.d.ten_length[m.actuator_trnid[:,0]]+extlen(m))/.05).astype(int)+2,4,11)
    jn=[mujoco.mj_id2name(m,3,j) for j in c.ind]; big=[i for i,x in enumerate(jn) if not x.startswith('break') and not any(k in x for k in("mcp","pm","md","mp_","ip_","cmc","mtp"))]
    td=mujoco.MjData(m); fr=[];P=[];A=[];seg=[];err=[];prev=q0; step=0; every=round(1/FPS/c.dt)
    def snap(qt):
        d=c.d; mujoco.mj_kinematics(m,d); mujoco.mj_tendon(m,d); td.qpos[:]=c.full(qt)[0]; mujoco.mj_kinematics(m,td)
        fr.append(np.concatenate([d.xpos[order_].ravel()*5000,d.xquat[order_].ravel()*32000,td.xpos[order_].ravel()*5000,td.xquat[order_].ravel()*32000]))
        P.append(paths(m,d,K).ravel()*10000); A.append(d.act*255); err.append(float(np.degrees(np.abs(d.qpos[c.ind]-qt))[big].mean()))
    for k in range(60): c.tick(q0)
    for pn,p in [x for x in POSES if x[0] not in skip]+[("Muscles off",None)]:
        seg.append(dict(name=pn,start=len(fr))); lim=p is None; qt=prev if lim else tgt(p)
        for k in range(round((LIMP if lim else T+HOLD)/c.dt)):
            if step%every==0: snap(ref if k else prev)
            x=min(1,(k*c.dt)/T); s=x**3*(10-15*x+6*x*x); ds=(30*x**2-60*x**3+30*x**4)/T; dds=(60*x-180*x**2+120*x**3)/T**2
            ref=prev+(qt-prev)*s; c.tick(ref,(qt-prev)*ds,(qt-prev)*dds,active=not lim); step+=1
        e=np.degrees(np.abs(c.d.qpos[c.ind]-qt))[big]; seg[-1]|=dict(end=len(fr),err=round(float(e.mean()),2),worst=round(float(e.max()),1))
        if not lim:
            o=np.argsort(-c.d.act); print(name,seg[-1]," max:",jn[big[int(e.argmax())]],"act",c.d.act.mean().round(3),[(names[i],c.d.act[i].round(2)) for i in o[:6]],flush=True)
        prev=qt
    f=np.array(fr); p=np.array(P); assert np.abs(f).max()<32767 and np.abs(p).max()<32767,(np.abs(f).max(),np.abs(p).max())
    n=len(f); body=f.round().astype('<i2'); pts=p.round().astype('<i2')
    np.array(A).clip(0,255).round().astype('u1').tofile(f"{OUT}/{name}-act.bin"); body.tofile(f"{OUT}/{name}-body.bin"); pts.tofile(f"{OUT}/{name}-path.bin")
    return m,c,dict(off=[i for i in range(m.nu) if c.disabled[i]],nb=len(order_),frames=n,seg=seg,err=[round(x,2) for x in err]),names,K
if __name__=="__main__":
    attach.FIT=pickle.load(open("bonefit.pkl","rb"))      # made by refit.py
    S={}
    if "damage" in sys.argv:
        KEEP=np.array([x["k"] for x in json.load(open(f"{OUT}/scene.json"))["muscles"]]); j=json.load(open(f"{OUT}/scene.json")); skip=("Arms out","Reach forward","Overhead","Double biceps","Bend and twist")
        for nm,kw in (("quads",dict(off=[r"(vas|recfem).*_r$"])),("seized",dict(seize=[r"(bf|semi).*_r$"])),("broken",dict(snap_bone=True))): j["runs"][nm]=run(nm,skip=skip,**kw)[2]
        h=halves(); C=[]; o=0; j["runs"]["broken"]["swap"]=dict(hide="femur_r",add=[])
        V=[];I=[];X=[];nv=ni=0
        for b,(v,F,cap) in zip((next(x["b"] for x in j["bones"] if x["n"]=="femur_r"),j["nbody"]),h):
            n=normals(v,F); V.append(v); I.append(F); X.append(np.c_[n*127,np.where(cap,18,122),np.full(len(v),60)]); j["runs"]["broken"]["swap"]["add"].append(dict(b=int(b),n="half",v=[nv,len(v)],f=[ni,len(F)])); nv+=len(v); ni+=len(F)
        (np.concatenate(V)*20000).round().astype("<i2").tofile(f"{OUT}/break-v.bin"); np.concatenate(I).astype("<u4").tofile(f"{OUT}/break-f.bin"); np.concatenate(X).round().astype("i1").tofile(f"{OUT}/break-n.bin")
        json.dump(j,open(f"{OUT}/scene.json","w"),separators=(",",":")); sys.exit()
    if "bones" in sys.argv:
        V,I,L=bones(build()); (V*20000).round().astype('<i2').tofile(f"{OUT}/bones-v.bin"); I.astype('<u4').tofile(f"{OUT}/bones-f.bin")
        j=json.load(open(f"{OUT}/scene.json")); j["bones"]=L; json.dump(j,open(f"{OUT}/scene.json","w"),separators=(",",":")); print("bones",len(V),len(I)); sys.exit()
    m,c,S["normal"],names,K=run("normal")
    _,_,S["weights"],_,_=run("weights",2.0,skip=("Bend and twist","High kick"))
    _,_,S["nobiceps"],_,_=run("nobiceps",0,[r"BIC(long|short)"])
    V,I,L=bones(m); print("bones",len(V),len(I))
    (V*20000).round().astype('<i2').tofile(f"{OUT}/bones-v.bin") if np.abs(V).max()*20000<32767 else print("RANGE",np.abs(V).max()); I.astype('<u4').tofile(f"{OUT}/bones-f.bin")
    # muscle size: volume = cross-section (peak force / 30 N per cm2) x fibre length
    p=m.actuator_gainprm; lr=m.actuator_lengthrange; L0=(lr[:,1]-lr[:,0])/(p[:,1]-p[:,0]); mid=lr.mean(1)
    fl=np.clip(L0,.03,.75*mid); vol=p[:,2]/30e4*fl
    # depth: how far the belly sits from bone in the rest pose
    d=mujoco.MjData(m); d.qpos[:]=c.full(target(c,{}))[0]; mujoco.mj_forward(m,d)
    bv=np.concatenate([V[l["v"][0]:sum(l["v"])]@d.xmat[l["b"]].reshape(3,3).T+d.xpos[l["b"]] for l in L]); tree=cKDTree(bv)
    el=extlen(m); pp=paths(m,d,K); adr=np.r_[0,np.cumsum(K)]
    dep=[tree.query(resample(pp[adr[i]:adr[i+1]],9)[2:7])[0].mean() for i in range(m.nu)]
    mus=[dict(n=names[i],k=int(K[i]),v=round(float(vol[i])*1e6,2),f=round(float(fl[i]),4),l=round(float(mid[i]+el[i]),4),d=round(float(dep[i]),4),F=round(float(p[i,2]))) for i in range(m.nu)]
    sheet=[[dict(i=names.index(n+z),e=e) for n,e in (("EO1",0),("EO2",1),("IO3",0),("EO3",1),("EO4",1),("IO2",0),("IO1",0))] for z in ("_r","_l")]+[[dict(i=names.index("rect_abd"+z),e=e) for z in ("_r","_l")] for e in (1,0)]
    tr=cKDTree(bv); E=np.array([tr.query(pp[a])[0] for i in range(m.nu) for a in (adr[i],adr[i+1]-1) if not names[i].startswith(("EO","IO"))]); print("ends off bone >10mm:",(E>.01).sum(),"of",len(E),"extended",len(EXT),"longest mm",round(max(x[2] for x in EXT.values())*1000))
    json.dump(dict(sheet=sheet,fps=FPS,nbody=int(m.nbody),bones=L,muscles=mus,hands=[mujoco.mj_name2id(m,1,"thirdmc_"+s) for s in "rl"],runs=S),open(f"{OUT}/scene.json","w"),separators=(",",":"))
    os.system(f"du -sh {OUT}; ls -la {OUT}")
