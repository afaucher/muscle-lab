"""Tiling surface grain: normal x,y in r,g, height in b, roughness change in a. Seamless, 512 px."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G
from scipy.spatial import cKDTree
N = 512; rng = np.random.default_rng(5); OUT = '/home/claude/pbuild'
gy, gx = np.mgrid[0:N, 0:N]
def cells(n, jitter=1.0, squash=1.0):
    m = int(np.sqrt(n)); i, j = np.mgrid[0:m, 0:m]; p = (np.stack([i, j], -1).reshape(-1, 2)+0.5+(rng.random((m*m, 2))-.5)*jitter)*N/m
    q = np.concatenate([p+np.array([a, b])*N for a in (-1, 0, 1) for b in (-1, 0, 1)]); d, k = cKDTree(q).query(np.stack([gy, gx], -1).reshape(-1, 2), k=2)
    return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), (k[:, 0] % (m*m)).reshape(N, N)
def fuzz(s):
    a = G(rng.standard_normal((N, N)), s, mode='wrap'); return a/a.std()
def norm(a): return (a-a.min())/(a.max()-a.min())
def out(name, h, k, rough):
    dx = (np.roll(h, -1, 1)-np.roll(h, 1, 1))*k; dy = (np.roll(h, -1, 0)-np.roll(h, 1, 0))*k; l = np.sqrt(dx*dx+dy*dy+1)
    a = np.stack([-dx/l*.5+.5, -dy/l*.5+.5, norm(h), np.clip(rough, 0, 1)], -1); Image.fromarray((a*255+.5).astype(np.uint8)).save(f'{OUT}/{name}.png')
d1, d2, _ = cells(1500); e1, e2, _ = cells(230)                      # leather: pebbles in bigger creased plates
h = 1-np.exp(-((d2-d1)/3.2)**1.3)+0.9*(1-np.exp(-((e2-e1)/3.6)**1.2))+0.10*fuzz(1.2)+0.16*fuzz(14); h = G(h, 0.8, mode='wrap'); out('grain_leather', h, 2.0, .42+.30*(1-norm(h))+.012*fuzz(20))
d1, d2, _ = cells(4000); h = np.exp(-(d1/3.0)**2)+.08*fuzz(1); h = G(h, .7, mode='wrap'); out('grain_polymer', h, 1.1, .5+.06*fuzz(9)-.15*norm(h))
d1, d2, _ = cells(2600, 1.1); h = 0.5*(1-np.exp(-((d2-d1)/2.6)**1.2))+.35*fuzz(2.2)*.4+.25*fuzz(7)*.5; h = G(h, .8, mode='wrap'); out('grain_skin', h, 1.4, .5+.09*fuzz(12))
u = gx/N*64; v = gy/N*64; tw = ((u+v)/2) % 1                           # cloth: a twill
h = np.sin(np.pi*tw)**.7*.8+.35*np.abs(np.sin(np.pi*u))+.18*fuzz(1.1); h = G(h, .8, mode='wrap'); out('grain_cloth', h, 1.6, .5+.08*fuzz(10))
scr = sum(np.roll(G(rng.standard_normal((N, N))*(rng.random((N, N)) > .985), (0.45, 26), mode='wrap'), 0)*12 for _ in range(1))  # metal: fine blasted grain with a few hairlines
h = .30*fuzz(.9)+.05*fuzz(4)+scr*.5; out('grain_metal', h, .16, .5+.07*fuzz(1.2)+.018*fuzz(16)+np.clip(np.abs(scr)*.3, 0, .3))
