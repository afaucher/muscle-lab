from z import *
from collections import Counter
for nm_,ch in (("rest",{}),("walk",WALK[2])):
    v,n=pose(ch); s=scene(v); lo,hi=v.min(0),v.max(0); x,y=np.meshgrid(np.arange(-.12,.12,.0015),np.arange(lo[1]+.98,lo[1]+1.25,.0015)); cx=(lo[0]+hi[0])/2; o=np.c_[x.ravel()+cx,y.ravel(),np.full(x.size,3.)]; dr=np.repeat([[0,0,-1.]],len(o),0); p,t,_=cast(s,o,dr); k=p>=0; f=Fa[p[k]]; fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); back=fn[:,2]<0
    print(D,nm_,[(a,round(100*c/k.sum(),1)) for a,c in Counter(P[i]["n"] for i in pid[p[k]]).most_common(7)],"back faces %.1f%%"%(100*back.mean()), Counter(P[i]["n"] for i in pid[p[k]][back]).most_common(3))
