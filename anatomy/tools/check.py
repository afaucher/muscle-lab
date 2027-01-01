"""Check species files: python anatomy/tools/check.py [name ...]   (no name: all of them)
Errors: broken structure, a number without a source or without saying how it was got, impossible values.
Warnings: numbers that disagree with each other and carry no note. Then a table of how much of the yardstick is filled.
Needs only Python itself."""
import sys,os,math,json,re; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
from fmt import ROOT,load,sources,val
HOW={"measured","derived","model","estimated","scaled","unverified"}
FAMILY={"free","fused","hinge","pivot","saddle","ball","rolling_hinge","sesamoid","spinal","sling","shell_pivot","helper"}
META={"name","src","how","note","side","mirrored","helper","meshes","parent","included_in","specimen","anatomical_name"}
KEYS=dict(
 segments=META|{"pos_m","quat_wxyz","mass_kg","mass_frac","com_m","com_frac","inertia_kgm2","inertia_quat_wxyz","inertia_transverse_kgm2","length_m","length_frac","count"},
 joints=META|{"child","family","dofs","observed","levels","axis_to_previous_deg"},
 wraps=META|{"segment","shape","radius_m","half_length_m","pos_m","quat_wxyz"},
 couplings=META|{"dof","follows","poly"},
 muscles=META|{"path","origin","insertion","action","mass_kg","fibre_length_m","pennation_deg","pcsa_cm2","peak_force_N","tendon_slack_m","tendon_length_m","tendon_csa_cm2","lever_arms","sim"},
 ligaments=META|{"path","origin","insertion","mass_kg","length_m","csa_cm2"},
 muscle_shapes=META|{"mass_kg","cables","origin","insertion"})
NUM={k for v in KEYS.values() for k in v}-META-{"child","family","dofs","observed","levels","segment","shape","dof","follows","path","origin","insertion","action","lever_arms","sim","cables"}
TOP={"format","version","species","latin","group","skeleton","licence","reference_body","frame","conventions","specific_tension_N_cm2","specimens","gaps","missing_muscles","segments","joints","couplings","wraps","muscles","ligaments","muscle_shapes","poses"}
def flat(x): return [z for y in x for z in flat(y)] if isinstance(x,(list,tuple)) else [x]
def check(name,src):
    S,here=load(name); E=[];W=[];tally={}
    def cite(o,up,where):
        s=(o.get("src") if isinstance(o,dict) else None) or up.get("src"); h=(o.get("how") if isinstance(o,dict) else None) or up.get("how")
        if s not in src: E.append(f"{where}: source {s!r} is not in sources.json")
        if h not in HOW: E.append(f"{where}: how={h!r}, must be one of {sorted(HOW)}")
        tally[h]=tally.get(h,0)+1
        if h in("estimated","scaled") and not ((isinstance(o,dict) and o.get("note")) or up.get("note")): E.append(f"{where}: an estimate must say in a note how it was made")
    def number(o,up,where):
        v=flat(val(o)); cite(o,up,where)
        if not v or not all(isinstance(x,(int,float)) and not isinstance(x,bool) and math.isfinite(x) for x in v): E.append(f"{where}: not a finite number: {val(o)!r} (leave a missing value out)")
    for k in S:
        if k not in TOP: E.append(f"unknown section {k!r}")
    for k in("format","version","species","latin","skeleton","licence","reference_body","frame","gaps","segments","joints","muscles"):
        if k not in S: E.append(f"section {k!r} is missing")
    if E: return S,E,W,tally
    f=S["frame"]; dot=lambda a,b:sum(x*y for x,y in zip(a,b)); cr=lambda a,b:[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
    if cr(f["forward"],f["left"])!=f["up"]: E.append("frame: forward x left must equal up")
    for sec,keys in KEYS.items():
        seen=set()
        for o in S.get(sec,[]):
            n=o.get("name") or o.get("dof"); w=f"{sec}/{n}"; key=(n,o.get("side")) if sec=="muscle_shapes" else n
            if sec!="muscle_shapes" and key in seen: E.append(f"{w}: name used twice")
            seen.add(key)
            for k in o:
                if k not in keys: E.append(f"{w}: unknown field {k!r}")
                elif k in NUM: number(o[k],o,f"{w}.{k}")
            for k in("origin","insertion"):
                if isinstance(o.get(k),dict): cite(o[k],o,f"{w}.{k}")
            sp=o.get("specimen")
            if sp and sp not in S.get("specimens",{}): E.append(f"{w}: specimen {sp!r} is not described")
    seg={s["name"]:s for s in S["segments"]}
    roots=[n for n,s in seg.items() if not s.get("parent")]
    if len(roots)!=1: E.append(f"need exactly one root segment, found {roots}")
    for n,s in seg.items():
        p,k=s,0
        while p and p.get("parent") and k<999:
            if p["parent"] not in seg: E.append(f"segments/{p['name']}: parent {p['parent']!r} does not exist"); break
            p=seg[p["parent"]]; k+=1
        if k>=999: E.append(f"segments/{n}: goes round in a circle")
        for q in s.get("meshes",[]):
            if not os.path.isfile(os.path.join(here,q)): E.append(f"segments/{n}: mesh {q} not found")
        for q in("mass_kg","length_m"):
            if q in s and val(s[q])<0: E.append(f"segments/{n}: {q} below zero")
        if "com_frac" in s and not 0<=val(s["com_frac"])<=1: E.append(f"segments/{n}: com_frac outside 0..1")
        if "inertia_kgm2" in s and not s.get("helper"):
            a,b,c=sorted(val(s["inertia_kgm2"]))
            if a<0 or a+b<c*.999: E.append(f"segments/{n}: impossible inertia {[a,b,c]}")
    dofs=set()
    for j in S["joints"]:
        w="joints/"+j["name"]
        if j.get("family") not in FAMILY: E.append(f"{w}: unknown family {j.get('family')!r}")
        if j.get("child") not in seg: E.append(f"{w}: child {j.get('child')!r} does not exist")
        elif seg[j["child"]].get("parent")!=j.get("parent"): E.append(f"{w}: parent disagrees with the segment's")
        for d in j.get("dofs",[]):
            if d["name"] in dofs: E.append(f"{w}: degree of freedom {d['name']} used twice")
            dofs.add(d["name"])
            if d.get("type") not in("hinge","slide"): E.append(f"{w}/{d['name']}: type must be hinge or slide")
            for k in set(d)-{"name","type","axis","centre_m","range_deg","range_m","range_total_deg","sim","note"}: E.append(f"{w}/{d['name']}: unknown field {k!r}")
            for k in("axis","centre_m","range_deg","range_m","range_total_deg"):
                if k in d: number(d[k],j,f"{w}/{d['name']}.{k}")
            if "axis" in d and abs(dot(val(d["axis"]),val(d["axis"]))-1)>1e-3: E.append(f"{w}/{d['name']}: axis is not length 1")
            for k in("range_deg","range_m"):
                if k in d and not val(d[k])[0]<=val(d[k])[1]: E.append(f"{w}/{d['name']}: {k} runs backwards")
        for o in j.get("observed",[]):
            if not {"dof","activity","joint_angle_deg"}<=set(o) and not {"dof","activity","total_deg"}<=set(o): E.append(f"{w}: an observed range needs dof, activity and joint_angle_deg or total_deg")
            else: number(o.get("joint_angle_deg",o.get("total_deg")),dict(j,**{k:o[k] for k in("src","how","note") if k in o}),f"{w}/observed {o['activity']}")
        for l in j.get("levels",[]):
            for k in l:
                if k not in("name","src","how","note"): number(l[k],dict(j,**{q:l[q] for q in("src","how","note") if q in l}),f"{w}/{l['name']}.{k}")
    for o in(o for j in S["joints"] for o in j.get("observed",[])):
        if o.get("dof") not in dofs: E.append(f"observed: no degree of freedom {o.get('dof')!r}")
    for c in S.get("couplings",[]):
        for k in("dof","follows"):
            if k in c and c[k] not in dofs: E.append(f"couplings: no degree of freedom {c[k]!r}")
    wr={w["name"] for w in S.get("wraps",[])}
    for w in S.get("wraps",[]):
        if w["segment"] not in seg: E.append(f"wraps/{w['name']}: no segment {w['segment']!r}")
    tension=S.get("specific_tension_N_cm2")
    for u in S["muscles"]+S.get("ligaments",[]):
        w="muscles/"+u["name"]
        for p in u.get("path",[]):
            if "wrap" in p:
                if p["wrap"] not in wr: E.append(f"{w}: no wrap {p['wrap']!r}")
            else:
                if p.get("segment") not in seg: E.append(f"{w}: no segment {p.get('segment')!r}")
                number(p["pos_m"],u,w+".path")
        for k in("origin","insertion"):
            for g in(u.get(k) or {}).get("segments",[]):
                if g not in seg: E.append(f"{w}: {k} names segment {g!r}, which does not exist")
        for a in u.get("lever_arms",[]):
            number(a.get("arm_m"),a,w+".lever_arm")
            if a.get("dof") not in dofs: E.append(f"{w}: lever arm about {a.get('dof')!r}, which does not exist")
            elif abs(a["arm_m"])>.5: W.append(f"{w}: lever arm of {a['arm_m']} m")
            if a.get("specimen") and a["specimen"] not in S.get("specimens",{}): E.append(f"{w}: specimen {a['specimen']!r} is not described")
        q={k:val(u[k]) for k in("mass_kg","fibre_length_m","pennation_deg","pcsa_cm2","peak_force_N") if k in u and isinstance(val(u[k]),(int,float))}
        for k,v in q.items():
            if v<0 or(v==0 and k!="pennation_deg"): E.append(f"{w}: {k} is {v}")
        noted=u.get("note") or any(isinstance(u.get(k),dict) and u[k].get("note") for k in q)
        if {"mass_kg","fibre_length_m","pcsa_cm2"}<=set(q) and min(q["fibre_length_m"],q["pcsa_cm2"])>0:
            e=q["mass_kg"]/1060/q["fibre_length_m"]*1e4; 
            if abs(q["pcsa_cm2"]/e-1)>.15 and abs(q["pcsa_cm2"]/(e*math.cos(math.radians(q.get("pennation_deg",0))))-1)>.15 and not noted: W.append(f"{w}: cross-section {q['pcsa_cm2']} cm2, but mass and fibre length give {e:.1f}")
        if {"peak_force_N","pcsa_cm2"}<=set(q) and not 15<q["peak_force_N"]/q["pcsa_cm2"]<130 and not noted: W.append(f"{w}: {q['peak_force_N']/q['pcsa_cm2']:.0f} N per cm2")
    ref=val(S["reference_body"].get("mass_kg"))
    if ref and any("mass_kg" in s for s in S["segments"]):
        t=sum(val(s["mass_kg"])*(2 if s.get("mirrored") else 1) for s in S["segments"] if "mass_kg" in s)
        if abs(t/ref-1)>.03: W.append(f"segments add up to {t:.1f} kg, body is {ref} kg")
    for p,q in S.get("poses",{}).items():
        for d in q["values"]:
            if d not in dofs: E.append(f"poses/{p}: no degree of freedom {d!r}")
    return S,E,W,tally
def filled(S):
    """How much of the yardstick has a number, in percent."""
    real=[s for s in S["segments"] if not s.get("helper") and not s.get("included_in")]; jn=[(j,d) for j in S["joints"] if j["family"] not in("free","helper") for d in j.get("dofs",[]) if d["type"]=="hinge"]; mu=S["muscles"]; total=len(mu)+len(S.get("missing_muscles",[]))
    pc=lambda k,n: f"{100*k/n:.0f}%" if n else "-"
    has=lambda o,*k: any(x in o for x in k)
    return {"bone surface":pc(sum(has(s,"meshes") for s in real),len(real)),"segment mass":pc(sum(has(s,"mass_kg") for s in real),len(real)),"mass centre":pc(sum(has(s,"com_m","com_frac") for s in real),len(real)),"inertia":pc(sum(3 if has(s,"inertia_kgm2") else has(s,"inertia_transverse_kgm2") for s in real),3*len(real)),
     "joint centre":pc(sum(has(d,"centre_m") for _,d in jn),len(jn)),"joint axis":pc(sum(has(d,"axis") for _,d in jn),len(jn)),"joint range":pc(sum(has(d,"range_deg","range_total_deg") for _,d in jn),len(jn)),
     "attachments":pc(sum(has(u,"path") or(has(u,"origin") and has(u,"insertion")) for u in mu),total),"muscle path":pc(sum(has(u,"path") for u in mu),total),"PCSA":pc(sum(has(u,"pcsa_cm2") for u in mu),total),"fibre length":pc(sum(has(u,"fibre_length_m") for u in mu),total),"pennation":pc(sum(has(u,"pennation_deg") for u in mu),total),"lever arm":pc(sum(bool(u.get("lever_arms")) for u in mu),total)}
if __name__=="__main__":
    names=sys.argv[1:] or sorted(n for n in os.listdir(os.path.join(ROOT,"species")) if os.path.isfile(os.path.join(ROOT,"species",n,"species.json"))); src=sources(); bad=0; cols={}
    for k,s in src.items():
        for f in("cite","url","licence","access","redistribute"):
            if f not in s: print(f"ERROR sources/{k}: no {f}"); bad+=1
    mv=json.load(open(os.path.join(ROOT,"movement_sources.json"),encoding="utf8"))["sources"]; seen={s["url"]:k for k,s in src.items() if s.get("url")}
    for k,s in mv.items():
        for f in("topic","cite","url","licence","access","redistribute"):
            if f not in s: print(f"ERROR movement_sources/{k}: no {f}"); bad+=1
        for u in {s.get("url"),"https://doi.org/"+s["doi"] if s.get("doi") else s.get("url")}:
            if u in seen: print(f"ERROR movement_sources/{k}: same link as {seen[u]}"); bad+=1
            seen[u]=k
    for k in re.findall(r"\(`(\w+)`\)",open(os.path.join(ROOT,"movement.md"),encoding="utf8").read()):
        if k not in mv: print(f"ERROR movement.md: source {k} is not in movement_sources.json"); bad+=1
    for n in names:
        S,E,W,t=check(n,src); bad+=len(E); print(f"\n{n}: {len(S.get('segments',[]))} segments, {len(S.get('joints',[]))} joints, {len(S.get('muscles',[]))} muscles; numbers by origin: "+", ".join(f"{k} {v}" for k,v in sorted(t.items(),key=lambda x:-x[1])))
        for x in E[:40]: print("  ERROR",x)
        for x in W[:40]: print("  warning",x)
        if not E: cols[n]=filled(S)
    if cols:
        print("\nHow much of the yardstick is filled\n"+"".ljust(15)+"".join(n.rjust(13) for n in cols))
        for k in next(iter(cols.values())): print(k.ljust(15)+"".join(c[k].rjust(13) for c in cols.values()))
    print("\n"+("FAILED" if bad else "ALL GOOD")); sys.exit(bool(bad))
