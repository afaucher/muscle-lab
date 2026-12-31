"""How Claude works in an open Lab window.
  python lab/ask.py look [name=view] [view=side] [joint=knee_r] [angle=...] [peel=3] [zoom=2] [time=0.5] [play=true] [move=Slam] [film=[20,0.2,0.08]] [press=undo|redo|balance|key] [click=[x,y]] [drag=[x0,y0,x1,y1]]   a picture in lab/out/<name>.png, the numbers in lab/out/state.json
  python lab/ask.py set pose/knee_angle_r=40 size/femur_r=1.2 [body=human] [force]      change the body; the window follows. What the user set by hand ("mine") is refused without force"""
import sys,json,os,time
HERE=os.path.dirname(os.path.abspath(__file__)); what,*a=sys.argv[1:] or ["help"]
def val(v):
    try: return json.loads(v)
    except ValueError: return v
kv=dict(x.split("=",1) for x in a if "=" in x); kv={k:val(v) for k,v in kv.items()}
if what=="look":
    p=HERE+"/out/ask.json"; os.makedirs(HERE+"/out",exist_ok=True); pic=f"{HERE}/out/{kv.get('name','view')}.png"; st=HERE+"/out/state.json"; t0=time.time(); was=os.path.getmtime(st) if os.path.exists(st) else 0
    open(p+".new","w").write(json.dumps(kv)); os.replace(p+".new",p)
    while time.time()-t0<(100 if "move" in kv or "film" in kv else 20) and (os.path.exists(p) or not os.path.exists(st) or os.path.getmtime(st)==was): time.sleep(.1)
    if os.path.exists(p): os.remove(p); sys.exit("The Lab did not answer. Is it open?")
    for k in range(20):                                               # it may still be writing
        try: s=json.load(open(st,encoding="utf8")); break
        except ValueError: time.sleep(.1)
    print(pic); L=s["loads"]; print({k:L[k] for k in ("floor","off")},"hardest:",sorted(((v["use"],j) for j,v in L["joints"].items() if abs(v["need"])>1),reverse=True)[:5],s["note"])
elif what=="set":
    f=f"{HERE}/bodies/{kv.pop('body','human')}.json"; b=json.load(open(f,encoding="utf8")); mine=b.get("mine",[]); held=[k for k in kv if any(k==m or k.startswith(m+"/") or m.startswith(k+"/") for m in mine)]
    if held and "force" not in a: sys.exit("Set by hand, so left alone: "+", ".join(held))
    odd=[k for k in kv if k.split("/")[0] not in ("name","size","limits","pose","motion","mine","cut","plan","build","curl")]
    if odd: sys.exit("Not part of a body (write pose/..., size/...): "+", ".join(odd))
    for k,v in kv.items():
        d=b; *w,l=k.split("/")
        for x in w: d=d.setdefault(x,{})
        if v is None: d.pop(l,None)
        else: d[l]=v
    open(f,"w",encoding="utf8",newline="\n").write(json.dumps(b,indent="\t",ensure_ascii=False)+"\n"); print("changed",", ".join(kv))
else: print(__doc__)
