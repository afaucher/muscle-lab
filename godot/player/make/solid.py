"""Signed distance solids in millimetres, and a mesher for them. x right, y up, -z forward (Godot's axes)."""
import numpy as np, struct, os, sys, time
from skimage.measure import marching_cubes
import fast_simplification as fs
from scipy.spatial import cKDTree
OUT = '/home/claude/pbuild'
F = np.float32
def v3(*a): return np.array(a, F)
def ln(a): return np.sqrt((a*a).sum(-1))
def unit(a): a = np.asarray(a, float); return a/np.linalg.norm(a)
def smin(a, b, k):
    if k <= 0: return np.minimum(a, b)
    h = np.maximum(k-np.abs(a-b), 0)/k
    return np.minimum(a, b)-h*h*h*k/6
def smax(a, b, k): return -smin(-a, -b, k)
def rmax(a, b, r):  # cut with a rounded edge
    if r <= 0: return np.maximum(a, b)
    return np.minimum(-r, np.maximum(a, b))+np.hypot(np.maximum(a+r, 0), np.maximum(b+r, 0))
def cmax(a, b, r): return np.maximum(np.maximum(a, b), (a+b+r)*0.70711)  # cut with a chamfer
def cmin(a, b, r): return -cmax(-a, -b, r)
def cut(a, b, r=0.4): return cmax(a, -b, r)
def move(P, c): return P-v3(*c)
def turn(P, axis, deg, c=(0, 0, 0)):
    """The point as seen by something turned by deg about the axis through c."""
    a = np.radians(-deg); c = v3(*c); Q = P-c; i, j = {'x': (1, 2), 'y': (2, 0), 'z': (0, 1)}[axis]
    R = Q.copy(); R[:, i] = np.cos(a)*Q[:, i]-np.sin(a)*Q[:, j]; R[:, j] = np.sin(a)*Q[:, i]+np.cos(a)*Q[:, j]
    return R+c
def box(P, lo, hi, r=0.0):
    lo = v3(*lo); hi = v3(*hi); q = np.abs(P-(lo+hi)/2)-(hi-lo)/2+r
    return ln(np.maximum(q, 0))+np.minimum(q.max(-1), 0)-r
def cbox(P, lo, hi, c=0.8):
    """Box with chamfered edges."""
    lo = v3(*lo); hi = v3(*hi); q = np.abs(P-(lo+hi)/2)-(hi-lo)/2
    return cmax(cmax(q[:, 0], q[:, 1], c), q[:, 2], c)
def ball(P, c, r): return ln(P-v3(*c))-r
def egg(P, c, r, M=None):
    Q = P-v3(*c)
    if M is not None: Q = Q@np.asarray(M, F).T
    r = v3(*r); k0 = ln(Q/r); k1 = ln(Q/(r*r))
    return k0*(k0-1)/np.maximum(k1, 1e-6)
def cone(P, a, b, ra, rb):
    """Round cone between a and b."""
    a = np.asarray(a, F); b = np.asarray(b, F); ba = b-a; l2 = ba@ba; rr = ra-rb; a2 = l2-rr*rr; il2 = 1/l2
    pa = P-a; y = pa@ba; z = y-l2; x = pa*l2-ba*y[:, None]; x2 = (x*x).sum(-1); y2 = y*y*l2; z2 = z*z*l2
    k = np.sign(rr)*rr*rr*x2
    out = (np.sqrt(np.maximum(x2*a2*il2, 0))+y*rr)*il2-ra
    m1 = np.sign(z)*a2*z2 > k; m2 = np.sign(y)*a2*y2 < k
    out = np.where(m1, np.sqrt(np.maximum(x2+z2, 0))*il2-rb, np.where(m2, np.sqrt(np.maximum(x2+y2, 0))*il2-ra, out))
    return out.astype(F)
def rod(P, axis, c, r, lo, hi, e=0.5):
    """Cylinder along an axis from lo to hi, edges chamfered by e."""
    k = 'xyz'.index(axis); o = [i for i in range(3) if i != k]; c = v3(*c)
    d = np.hypot(P[:, o[0]]-c[o[0]], P[:, o[1]]-c[o[1]])-r
    return cmax(d, np.abs(P[:, k]-(lo+hi)/2)-(hi-lo)/2, e)
def poly(u, v, pts):
    """Distance to a polygon in the plane."""
    pts = np.array(pts, F); n = len(pts); d = np.full(len(u), 1e9, F); s = np.ones(len(u), F); j = n-1
    for i in range(n):
        e = pts[j]-pts[i]; wx = u-pts[i, 0]; wy = v-pts[i, 1]; t = np.clip((wx*e[0]+wy*e[1])/(e@e), 0, 1)
        d = np.minimum(d, (wx-e[0]*t)**2+(wy-e[1]*t)**2)
        c = np.stack([v >= pts[i, 1], v < pts[j, 1], e[0]*wy > e[1]*wx]); s = np.where(c.all(0) | (~c).all(0), -s, s); j = i
    return s*np.sqrt(d)
def noise(P, f, seed=0):
    Q = P*f; i = np.floor(Q).astype(np.int64); t = Q-i; t = t*t*(3-2*t); o = 0
    for x in (0, 1):
        for y in (0, 1):
            for z in (0, 1):
                h = ((i[:, 0]+x)*73856093 ^ (i[:, 1]+y)*19349663 ^ (i[:, 2]+z)*83492791 ^ seed*7919) & 0x7fffffff
                h = (h*1103515245+12345) & 0x7fffffff; h = (h ^ (h >> 13))*1274126177 & 0x7fffffff
                o = o+(h/0x7fffffff*2-1)*(t[:, 0] if x else 1-t[:, 0])*(t[:, 1] if y else 1-t[:, 1])*(t[:, 2] if z else 1-t[:, 2])
    return o.astype(F)

def run(f, P, n=400000): return np.concatenate([f(P[i:i+n]).astype(F) for i in range(0, len(P), n)]) if len(P) else np.zeros(0, F)
def grad(f, P, e=0.12):
    k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F)
    g = sum(k[i]*run(f, P+k[i]*e)[:, None] for i in range(4)); return g/np.maximum(ln(g), 1e-9)[:, None]

def mesh(f, lo, hi, vox=0.8, tris=20000):
    B = 8; lo = np.array(lo, float); n = np.ceil((np.array(hi)-lo)/(vox*B)).astype(int)
    g = np.stack(np.meshgrid(*[np.arange(k) for k in n], indexing='ij'), -1).reshape(-1, 3)
    d = run(f, (lo+(g+0.5)*B*vox).astype(F)); near = np.abs(d) < B*vox*1.25
    V = np.where(d.reshape(n) > 0, 9.0, -9.0).astype(F).repeat(B, 0).repeat(B, 1).repeat(B, 2)
    o = np.stack(np.meshgrid(*[np.arange(B)]*3, indexing='ij'), -1).reshape(-1, 3); gg = g[near]
    idx = (gg[:, None]*B+o[None]).reshape(-1, 3); V[idx[:, 0], idx[:, 1], idx[:, 2]] = run(f, (lo+idx*vox).astype(F))
    v, t, _, _ = marching_cubes(V, 0.0); v = (lo+v*vox).astype(F); t = t[:, ::-1].astype(np.int32)
    def settle(v, k=2):
        for _ in range(k): v = v-np.clip(run(f, v), -vox, vox)[:, None]*grad(f, v)
        return v.astype(F)
    v = settle(v)
    if tris and len(t) > tris:
        v, t = fs.simplify(v, t, 1-tris/len(t), agg=4); t = t.astype(np.int32); v = settle(v.astype(F), 1)
    a = v[t[:, 0]]; c = np.cross(v[t[:, 1]]-a, v[t[:, 2]]-a); keep = ln(c) > 1e-6; t = t[keep]
    return v, t

def facing(v, t, f):  # make sure triangles wind outward (counter-clockwise from outside here)
    c = np.cross(v[t[:, 1]]-v[t[:, 0]], v[t[:, 2]]-v[t[:, 0]]); m = v[t].mean(1); s = (c*grad(f, m[:].astype(F))).sum(-1)
    return t if np.median(s) > 0 else t[:, ::-1]
def hard_normals(v, t, deg=32):
    """Weighted normals: big faces win, corners sharper than deg are split."""
    fn = np.cross(v[t[:, 1]]-v[t[:, 0]], v[t[:, 2]]-v[t[:, 0]]); un = fn/np.maximum(ln(fn), 1e-12)[:, None]
    corner = t.reshape(-1); face = np.repeat(np.arange(len(t)), 3); order = np.argsort(corner, kind='stable'); cs = corner[order]
    start = np.searchsorted(cs, np.arange(len(v))); end = np.searchsorted(cs, np.arange(len(v)), 'right'); N = np.zeros((len(corner), 3)); ct = np.cos(np.radians(deg))
    for i in range(len(v)):
        o = order[start[i]:end[i]]; fi = face[o]
        w = (un[fi]@un[fi].T > ct).astype(float); n = w@fn[fi]; N[o] = n
    N /= np.maximum(ln(N), 1e-12)[:, None]
    key = np.concatenate([corner[:, None], np.round(N*200)], 1).astype(np.int64); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return v[corner[first]], N[first].astype(F), inv.reshape(-1, 3).astype(np.int32)
def shade(v, n, f, world):
    """r how open (baked occlusion), g worn edge, b hollow, a random"""
    occ = np.zeros(len(v)); 
    for h, w in ((1.5, .30), (4, .26), (9, .2), (18, .14), (32, .10)): occ += w*np.clip((h-run(world, (v+n*h).astype(F)))/h, 0, 1)
    edge = np.clip(1.0+run(f, (v-n*1.3).astype(F))/1.3, 0, 1); hollow = np.clip(1.0-run(f, (v+n*1.3).astype(F))/1.3, 0, 1)
    return np.stack([np.clip(1-occ*1.05, 0.03, 1), edge, hollow, np.ones(len(v))], 1).astype(F)
def save(name, v, n, c, t):
    with open(f'{OUT}/{name}.bin', 'wb') as o:
        o.write(struct.pack('<ii', len(v), len(t)*3)); o.write((v/1000).astype('<f4').tobytes()); o.write(n.astype('<f4').tobytes()); o.write((c*255).astype(np.uint8).tobytes()); o.write(t[:, ::-1].astype('<i4').tobytes())
    print(f'  {name}: {len(v)} verts {len(t)} tris', flush=True)
def make(name, f, lo, hi, world=None, vox=0.7, tris=12000, hard=True):
    v, t = mesh(f, lo, hi, vox, tris); t = facing(v, t, f)
    if hard: v, n, t = hard_normals(v, t)
    else: n = grad(f, v, 0.25)
    save(name, v, n, shade(v, n, f, world or f), t)
