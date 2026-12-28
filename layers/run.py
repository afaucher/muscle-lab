from z import *
r=report(); print("share of what you see with another muscle's skin right behind it, within .2 .5 1 2 mm")
print("rest",(r[0]*100).round(1)); print("walk",(r[1:9].mean(0)*100).round(1)); print("claw",(r[9]*100).round(1))
# flips: between one frame of the walk and the next, which part is in front at the same bit of flesh?
from collections import Counter
v0_,_=pose({}); s0=scene(v0_); g,a,b,T,Bc,Dr=gaps(v0_,s0); C=Counter(); tot=[]; ever=np.zeros(len(T),int)
for ch in WALK[1:]:
    v,n=pose(ch); fn=np.cross(v[Fa[T,1]]-v[Fa[T,0]],v[Fa[T,2]]-v[Fa[T,0]]); fn/=np.linalg.norm(fn,axis=1,keepdims=True)+1e-12
    sw,t=swallowed(v,T,Bc,-fn,scene(v)); ever+=sw; tot.append(sw.mean())
print("seen at rest but buried (<12 mm) in the walk: %.1f%% a frame, %.1f%% at some time but not always"%(100*np.mean(tot),100*np.mean((ever>0)&(ever<8))))
fl=(ever>0)&(ever<8); c=Counter(P[i]["n"] for i in a[fl]); print(c.most_common(25)); c=Counter(P[i]["n"] for i in a[g<.0005]); print(c.most_common(25))
sw,t=swallowed(v0_,T,Bc,-np.cross(v0_[Fa[T,1]]-v0_[Fa[T,0]],v0_[Fa[T,2]]-v0_[Fa[T,0]])/1.,s0); print("buried at rest already %.1f%%"%(100*sw.mean()))
