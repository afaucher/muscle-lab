import sys; sys.path.insert(0,'creatures'); import numpy as np
from PIL import Image,ImageDraw
def splat(bones,view,W=420,H=420,pts=(),center=None,span=None,cols=None,bg=(24,26,30)):
    """bones: list of (V,F,rgb). view: yaw,pitch degrees"""
    ya,pi=np.radians(view); R=np.array([[np.cos(ya),0,-np.sin(ya)],[0,1,0],[np.sin(ya),0,np.cos(ya)]]); P=np.array([[1,0,0],[0,np.cos(pi),-np.sin(pi)],[0,np.sin(pi),np.cos(pi)]]); M=P@R
    al=np.vstack([b[0] for b in bones]); lo,hi=al.min(0),al.max(0); c=(lo+hi)/2 if center is None else np.array(center); 
    q=(al-c)@M.T; span=span or 1.06*max(np.ptp(q[:,0])*H/W,np.ptp(q[:,1])); 
    if center is None: c=c+M.T@np.array([(q[:,0].min()+q[:,0].max())/2,(q[:,1].min()+q[:,1].max())/2,0])
    k=H/span; rng=np.random.default_rng(0); XY=[];D=[];C=[]
    for V,F,col in bones:
        q=(V-c)@M.T; a,b,d=q[F[:,0]],q[F[:,1]],q[F[:,2]]; n=np.cross(b-a,d-a); ar=np.linalg.norm(n,axis=1)*.5; n=n/(2*ar[:,None]+1e-12); N=np.maximum(1,np.ceil(ar*k*k*2.2)).astype(int); i=np.repeat(np.arange(len(F)),N); u=rng.random((len(i),2)); f=u.sum(1)>1; u[f]=1-u[f]; p=a[i]+(b-a)[i]*u[:,:1]+(d-a)[i]*u[:,1:]
        l=np.abs(n@np.array([.35,.55,.76])); XY.append(p[:,:2]); D.append(p[:,2]); C.append((np.array(col)*(.25+.75*l[:,None]))[i])
    XY=np.vstack(XY);D=np.concatenate(D);C=np.vstack(C); x=(W/2+XY[:,0]*k).astype(int); y=(H/2-XY[:,1]*k).astype(int); ok=(x>=0)&(x<W)&(y>=0)&(y<H); x,y,D,C=x[ok],y[ok],D[ok],C[ok]; o=np.argsort(D,kind='stable'); im=np.zeros((H,W,3),'u1')+np.array(bg,'u1'); im[y[o],x[o]]=C[o].clip(0,255); im=Image.fromarray(im); d=ImageDraw.Draw(im)
    for p,col in pts: q=M@(np.array(p)-c); X_,Y_=W/2+q[0]*k,H/2-q[1]*k; d.ellipse((X_-3,Y_-3,X_+3,Y_+3),outline=col,width=2)
    return im
def row(ims): S=Image.new('RGB',(sum(i.width for i in ims),max(i.height for i in ims))); x=0
def grid(ims,n):
    w,h=ims[0].size; S=Image.new('RGB',(w*n,h*-(-len(ims)//n))); [S.paste(i,(w*(k%n),h*(k//n))) for k,i in enumerate(ims)]; return S
