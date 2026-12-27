#!/usr/bin/env python3
"""python3 pack_godot.py ../atlas fibres.bin godot_verts.bin
Unpacks fibres.bin into ready-made Godot vertex data for the muscles (first muscle vertices of v.bin, same order).
Per vertex, 18 little-endian float32 (72 bytes), y-up, metres:
  pos 3 | normal 3 | CUSTOM0 4 (fibre dir, da/dx) | CUSTOM1 4 (rest pos, db/dx) | CUSTOM2 3 (a,b,s) | tendon 1
Crevice shading goes in the sign-free 18th value with the tendon: value = floor(ao*255) + tendon*0.99.
CUSTOM2.w (seed) is the muscle number * 0.61803 mod 1. Atlas z-up (x,y,z) becomes Godot (x,z,-y)."""
import sys,json,numpy as np
A,FB,OUT=(sys.argv[1:4]+['../atlas','fibres.bin','godot_verts.bin'][len(sys.argv)-1:])
d=json.load(open(A+'/atlas.json'));V=np.fromfile(A+'/v.bin','<i2').reshape(-1,3)/16000;Ni=np.fromfile(A+'/n.bin','i1').reshape(-1,4);F=np.fromfile(A+'/f.bin','<u4').reshape(-1,3).astype(int)
I=np.fromfile(FB,'<i2').reshape(-1,4);n=len(I);Y=I[:,3].copy().view('<u2');nrm=lambda x:x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-12)
ax=np.argmin(np.abs(Ni[:n,:3].astype(int)),1);r=np.zeros((n,3));r[np.arange(n),ax]=1;N=nrm(Ni[:n,:3].astype(float));x=nrm(np.cross(N,r));y=np.cross(N,x);a=(Y&255)/256*2*np.pi
T=x*np.cos(a)[:,None]+y*np.sin(a)[:,None];B=np.cross(N,T);ab=I[:,:2]/16000;K=np.zeros((n,2));W=np.zeros(n)
for m in d['muscles']:
    s,_,f,k=m['g'];t=F[f:f+k]+s;e=V[t[:,1]]-V[t[:,0]];g=V[t[:,2]]-V[t[:,0]];ee,eg,gg=(e*e).sum(1),(e*g).sum(1),(g*g).sum(1);D=np.maximum(ee*gg-eg*eg,1e-16);Ar=np.sqrt(D)
    for h in range(2):
        u=ab[t[:,1],h]-ab[t[:,0],h];v=ab[t[:,2],h]-ab[t[:,0],h];q=e*((gg*u-eg*v)/D)[:,None]+g*((ee*v-eg*u)/D)[:,None]
        for c in range(3):np.add.at(K[:,h],t[:,c],Ar*(q*B[t[:,c]]).sum(1))
    for c in range(3):np.add.at(W,t[:,c],Ar)
K/=np.maximum(W,1e-12)[:,None];l=np.linalg.norm(K,axis=1);K*=np.minimum(1,1.6/np.maximum(l,1e-9))[:,None]
up=lambda v:np.stack([v[:,0],v[:,2],-v[:,1]],1);P=up(V[:n])
np.hstack([P,up(N),up(T),K[:,:1],P,K[:,1:],ab,I[:,2:3]/16000,((Y>>8)+np.clip(Ni[:n,3:]/127,0,1)[:,0]*.99)[:,None]]).astype('<f4').tofile(OUT);print(OUT,n,'vertices')
