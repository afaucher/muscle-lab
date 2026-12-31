"""Pictures of the physics walks: python creatures/drive_film.py 1 [seconds] [seed] writes lab/out/walk01.gif and walk01.png.
A muscle is dark when it rests and glows when it works hard."""
import sys; from drive import *; from PIL import Image,ImageDraw,ImageFont
def dressed(D):
    """the same model with the real bones and muscles hung on it, only for drawing"""
    x=D["xml"]; S=D["skin"]; of=D["of_"]; piv=D["piv"]; ass=[]; geo={}; sk=[]; f=lambda a: " ".join("%.4f"%q for q in np.ravel(a)); g=lambda a: " ".join(map(str,np.ravel(a)))
    x=re.sub(r"<tendon>.*</tendon><actuator>.*</actuator>","",x); x=re.sub(r"<site [^>]*/>","",x)
    own=np.zeros(len(S["bv"]),int)
    for i,(a,e) in enumerate(zip(S["boff"],S["boff"][1:])): own[a:e]=of[D["of"][i]]
    def skin(name,V,F,I,Wt,col):
        o=f'<skin name="{name}" rgba="{col}" vertex="{f(V)}" face="{g(F)}">'
        for b in np.unique(I[Wt>0]): w=(Wt*(I==b)).sum(1); k=np.where(w>0)[0]; o+=f'<bone body="b{b}" bindpos="{f(piv[b])}" bindquat="1 0 0 0" vertid="{g(k)}" vertweight="{f(w[k])}"/>'
        sk.append(o+"</skin>")
    skin("bones",S["bv"]@W.T,S["bf"],own[:,None],np.ones((len(own),1)),".86 .82 .72 1"); O=np.array(of); order=sorted(range(len(D["muscles"])),key=lambda i:-D["muscles"][i]["layer"]); F=S["mf"]
    for q,(i,a,e) in enumerate(zip(order,S["moff"],S["moff"][1:])):
        t=F[(F[:,0]>=a)&(F[:,0]<e)]-a
        if len(t): skin(f"k{i}",S["mv"][a:e]@W.T,t,O[S["mi"][a:e]],S["mw"][a:e]/S["mw"][a:e].sum(1)[:,None],".5 .16 .14 1")
    x=x.replace("<worldbody>",'<asset><texture type="skybox" builtin="flat" rgb1=".13 .14 .16" rgb2=".13 .14 .16" width="32" height="32"/><texture name="t" type="2d" builtin="checker" rgb1=".24 .26 .29" rgb2=".20 .22 .25" width="256" height="256"/><material name="fl" texture="t" texrepeat="1 1" texuniform="true"/></asset><worldbody><light pos="-3 -4 6" dir=".4 .5 -1" directional="true" diffuse=".35 .35 .35" castshadow="false"/>').replace('type="plane"','type="plane" material="fl"'); x=x.replace("</mujoco>","<deformable>"+"".join(sk)+"</deformable></mujoco>"); return mujoco.MjModel.from_xml_string(x)
class Film:
    def __init__(s,D,w=480,h=480,yaw=60,pitch=-8,dist=None,look=None):
        s.D=D; s.m=dressed(D); s.d=mujoco.MjData(s.m); s.r=mujoco.Renderer(s.m,h,w); s.o=mujoco.MjvOption(); s.o.geomgroup[3]=0; s.o.flags[mujoco.mjtVisFlag.mjVIS_SKIN]=1; s.c=mujoco.MjvCamera(); s.c.azimuth=yaw; s.c.elevation=pitch; H=np.ptp(D["skin"]["bv"][:,1]); L=np.ptp(D["skin"]["bv"][:,2]); s.c.distance=dist or 1.45*max(H,L)+.6; s.z=look or H*.5
        s.id=[(mujoco.mj_name2id(s.m,mujoco.mjtObj.mjOBJ_SKIN,f"k{a}"),k) for k,a in enumerate(D["keep"])]
    def shot(s,q,act,text="",at=None,yaw=None):
        s.d.qpos[:]=q; mujoco.mj_forward(s.m,s.d); c=s.d.subtree_com[0]; s.c.lookat[:]=[c[0],c[1],s.z] if at is None else at
        if yaw is not None: s.c.azimuth=yaw
        for i,k in s.id:
            if i>=0: a=float(act[k])**.7; s.m.skin_rgba[i]=[.36+.64*a,.13+.42*a,.12+.05*a,1]
        s.r.update_scene(s.d,s.c,s.o); im=Image.fromarray(s.r.render())
        if text: ImageDraw.Draw(im).text((10,8),text,fill=(235,235,235),font=ImageFont.truetype("arial.ttf",16))
        return im
def film(n,secs=10,seed=0,fps=20,out=None,plan=False,**k):
    B=Body(n,**k); B.begin(seed=seed); F=Film(B.D); ims=[]; every=round(1/fps/B.dt)
    def each(i):
        if i%every==0: ims.append(F.shot(B.d.qpos,B.d.act,"%s   %.1f s   %.1f m"%(B.D["name"],B.t,-B.d.subtree_com[0][1]+B.hip[1])))
    ok=B.go(secs,each); print(B.told(ok)); out=out or f"{HERE}/../lab/out/walk{n:02d}"; ims[0].save(out+".gif",save_all=True,append_images=ims[1:],duration=1000//fps,loop=0,optimize=True); k=np.linspace(0,len(ims)-1,min(8,len(ims))).astype(int); S=Image.new("RGB",(ims[0].width*4,ims[0].height*-(-len(k)//4))); [S.paste(ims[j],(ims[0].width*(i%4),ims[0].height*(i//4))) for i,j in enumerate(k)]; S.save(out+".png"); return ok
if __name__=="__main__": film(int(sys.argv[1]),float(sys.argv[2]) if len(sys.argv)>2 else 10,int(sys.argv[3]) if len(sys.argv)>3 else 0)
