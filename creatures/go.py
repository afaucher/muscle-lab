from run import *
for n in sys.argv[1].split(","):
    B=make(n); print("  ",{k:(float(a) if a is not None else None,float(b) if b is not None else None) for k,(a,b) in B.err.items()}); t=time.time(); g=dict(GAIT[n]); g.update(eval("dict(%s)"%(sys.argv[3] if len(sys.argv)>3 else ""))); ok=B.walk(secs=float(sys.argv[2]),**g); p=np.array(B.path); print("  ok" if ok else "  failed","went",(p[-1]-p[0]).round(2),"m in",round(B.t,1),"s, effort",round(float(np.mean(B.effort)),3),"seconds to work out",round(time.time()-t))
