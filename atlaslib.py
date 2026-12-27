import json,numpy as np,re
R="/home/claude/dl/human-atlas/public/models/"
A=json.load(open(R+"atlas.json")); _c={}
def part(p):
    c=p["chunk"]
    if c not in _c: _c[c]=open(R+f"body-{c}.bin","rb").read()
    b=_c[c]; v=np.frombuffer(b,"<f4",p["vertexCount"]*3,p["positions"]).reshape(-1,3).astype(float); f=np.frombuffer(b,"<u4",p["indexCount"],p["indices"]).reshape(-1,3).astype(int)
    return np.c_[v[:,0],-v[:,2],v[:,1]],f      # y-up -> z-up
