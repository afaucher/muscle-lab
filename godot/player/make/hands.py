"""Hands in fingerless leather gloves, built from joint positions round whatever they hold."""
from solid import *
import pistol
def lerp(a, b, t): return np.asarray(a, float)*(1-t)+np.asarray(b, float)*t
R = {'index': (10.2, 9.3, 8.3, 7.0), 'middle': (10.4, 9.6, 8.6, 7.2), 'ring': (10.0, 9.1, 8.2, 6.9), 'little': (9.0, 8.0, 7.2, 6.1), 'thumb': (13.5, 11.6, 10.4, 8.0)}
N4 = ['index', 'middle', 'ring', 'little']
class Hand:
    """joints: finger -> four points (knuckle, middle joint, end joint, middle of the fingertip); thumb: base, knuckle, joint, tip. wrist, elbow: points. back: which way the back of the hand faces."""
    def __init__(s, joints, wrist, elbow, back, press=None, seed=1, cloth=(35.5, 27), thumb_back=None):
        s.j = {k: np.array(v, float) for k, v in joints.items()}; s.w = np.array(wrist, float); s.e = np.array(elbow, float); s.back = unit(back); s.press = press; s.seed = seed; s.cloth = cloth
        s.fore = unit(s.e-s.w); s.long = unit(s.j['middle'][0]-s.w); s.lat = unit(np.cross(s.back, s.long)); 
        if (s.j['index'][0]-s.j['little'][0])@s.lat < 0: s.lat = -s.lat
        s.back = unit(np.cross(s.lat, s.long)*np.sign(np.cross(s.lat, s.long)@s.back))
        s.carp = {k: s.w+s.long*12+s.lat*o for k, o in zip(N4, (15, 5.5, -4.5, -14))}
        s.dors = {}
        for k, p in s.j.items():      # which way the back of the last bone faces: away from the curl
            a, b = unit(p[2]-p[1]), unit(p[3]-p[2]); up = a-b*(a@b)
            if k == 'thumb': up = np.array(thumb_back if thumb_back is not None else s.back+s.lat, float); up = up-b*(up@b)
            elif ln(up) < .15: up = s.back-b*(s.back@b)
            s.dors[k] = unit(up)
        s.hem = {}
        for k in N4: s.hem[k] = (lerp(s.j[k][1], s.j[k][2], .42), unit(s.j[k][2]-s.j[k][1]))
        s.hem['thumb'] = (lerp(s.j['thumb'][1], s.j['thumb'][2], .80), unit(s.j['thumb'][2]-s.j['thumb'][1]))
    def finger(s, P, k, g=0.0, skin=False):
        p, r = s.j[k], R[k]; d1 = cone(P, p[0], p[1], r[0], r[1]); d2 = cone(P, p[1], p[2], r[1]*.97, r[2]); up = s.dors[k]
        ax = unit(p[3]-p[2]); d3 = cone(P, p[2], p[3], r[2]*.98, r[3])
        d3 = smin(d3, egg(P, lerp(p[2], p[3], .78)-up*r[3]*.20, (r[3]*1.07, r[3]*.92, r[3]*1.45), np.stack([np.cross(up, ax), up, ax])), 3)      # the pad
        d3 = smax(d3, (P-v3(*p[3]))@v3(*up)-r[3]*.80, 2.5)                                          # flatter on the nail side
        d = smin(smin(d1, d2, 3.5), d3, 3.0)
        kn = p[1]+(unit(p[1]-p[0])-unit(p[2]-p[1]))*r[1]*.22; d = smin(d, ball(P, kn, r[1]*.97), 3)          # the bony middle joint
        kn = p[2]+(unit(p[2]-p[1])-unit(p[3]-p[2]))*r[2]*.18; d = smin(d, ball(P, kn, r[2]*.95), 3)
        if skin:
            for q, a, w in ((p[2], unit(p[3]-p[1]), .30), (lerp(p[1], p[2], .75), unit(p[2]-p[1]), .12)):
                t = (P-v3(*q))@v3(*a); side = np.clip(((P-v3(*q))@v3(*up))/r[2], -1, 1)
                d = d+w*(.45+.55*np.abs(side))*np.cos(t*2.55+.8*noise(P, .35, 3))*np.exp(-(t/3.4)**2)
        return d-g
    def palm(s, P):
        d = None
        for k, ra in zip(N4, (13.5, 14, 13.2, 12)):
            c = cone(P, s.carp[k], s.j[k][0]-s.back*1.0, ra, R[k][0]+.8); d = c if d is None else smin(d, c, 11)
        t = s.j['thumb']; th = cone(P, t[0], t[1], 17, R['thumb'][1]+1.2); d = smin(d, th, 15)
        d = smin(d, cone(P, s.carp['index']-s.back*5, lerp(t[0], t[1], .55), 13, 13), 12)                     # ball of the thumb
        web = cone(P, lerp(t[0], t[1], .75), lerp(s.carp['index'], s.j['index'][0], .62)-s.back*2, 8, 8); d = smin(d, web, 13)      # web
        d = smin(d, cone(P, s.carp['little']-s.back*7, lerp(s.carp['little'], s.j['little'][0], .6)-s.back*6, 13, 11), 9)
        for k in N4: d = smin(d, ball(P, s.j[k][0]+s.back*2.0, R[k][0]*.98), 5)                   # knuckles
        w = P-v3(*s.w); a = w@v3(*s.fore); arm = np.sqrt((w@v3(*s.lat)/1.18)**2+(w@v3(*s.back)*1.12)**2+0*a)-25
        return smin(d, np.maximum(arm, np.maximum(-a-6, a-60)), 10)
    def bare(s, P):
        d = None
        for k in list(N4)+['thumb']:
            c, a = s.hem[k]; f = np.maximum(s.finger(P, k, 0, True), -((P-v3(*c))@v3(*a))-3.0)
            q = s.j[k]; far = (P-v3(*q[3]))@v3(*unit(q[3]-q[2])); d = f if d is None else np.minimum(d, f)
        return s.pressed(d, P, .15)
    def nail(s, P, k):
        q, r, up = s.j[k], R[k], s.dors[k]; ax = unit(q[3]-q[2]); side = np.cross(up, ax); M = np.stack([side, up, ax]).astype(F); o = lerp(q[2], q[3], .86)
        L = (P-v3(*o))@M.T; w = r[3]*.80; h = r[3]*1.0
        curve = np.hypot(L[:, 0]*.86, L[:, 1]+r[3]*.35)-r[3]*1.12+np.maximum(L[:, 2]-.5, 0)**2*.05+np.maximum(-L[:, 2], 0)*.05
        out = np.hypot(np.maximum(np.abs(L[:, 0])-w*.25, 0)/(w*.75), np.where(L[:, 2] > 0, L[:, 2]/(h*.86), L[:, 2]/(h*.85)))-1
        return rmax(np.abs(curve)-.40, out*w*.8, .3)
    def nails(s, P):
        d = np.minimum.reduce([s.nail(P, k) for k in list(N4)+['thumb']]); return s.pressed(d, P, .1)
    def pressed(s, d, P, gap): return d if s.press is None else smax(d, -(s.press(P)-gap), 1.2)
    def glove(s, P):
        g = 1.5; d = s.palm(P)-g; joint = np.zeros(len(P), F)
        for k in list(N4)+['thumb']:
            c, a = s.hem[k]; t = (P-v3(*c))@v3(*a); f = s.finger(P, k, g)
            hem = np.exp(-((t+1.9)/1.5)**2)*.75-np.exp(-((t+4.6)/.6)**2)*.45; q = s.j[k]
            near = ln(P-v3(*c)) < 22; f = f-np.where(near, hem, 0)
            bend = s.j[k][1]; ax = unit(q[2]-q[0]); u = (P-v3(*bend))@v3(*ax); f = f+.42*np.cos(u*1.45+1.6*noise(P, .16, s.seed+7))*np.exp(-(u/6.5)**2)*(ln(P-v3(*bend)) < 20)
            f = cmax(f, t, .7); d = smin(d, f, 5.0 if k != 'thumb' else 7)
        # leather: soft folds, seams along the back, a padded bar over the knuckles
        up = (P-v3(*s.w))@v3(*s.back); lat = (P-v3(*s.w))@v3(*s.lat); lon = (P-v3(*s.w))@v3(*s.long)
        kn = np.stack([s.j[k][0] for k in N4]); onback = np.clip(((P-v3(*kn.mean(0)))@v3(*s.back)+8)/6, 0, 1)
        d = d-1.7*np.clip(1-(np.abs(cone(P, s.j['index'][0]+s.back*10+s.lat*2, s.j['little'][0]+s.back*9-s.lat*2, 1, 1))-8.5)/1.6, 0, 1)*onback
        for i in range(3):
            a = (s.j[N4[i]][0]+s.j[N4[i+1]][0])/2-s.long*8; b = a-s.long*46+((s.carp[N4[i]]+s.carp[N4[i+1]])/2-a)@s.lat*s.lat*.6
            ba = b-a; pa = P-v3(*a); h = np.clip(pa@v3(*ba)/(ba@ba), 0, 1); q = pa-h[:, None]*v3(*ba); q = q-(q@v3(*s.back))[:, None]*v3(*s.back)
            e = ln(q); d = d+onback*(.95*np.exp(-(e/.75)**2)-.35*np.exp(-((e-2.2)/1.3)**2))
        t = s.j['thumb']; m = lerp(t[0], t[1], .35)+s.lat*4; e = np.abs((P-v3(*m))@v3(*unit(np.cross(unit(t[1]-t[0]), s.back))))   # seam round the thumb
        ring = np.abs(s.ring(P)); d = d+.8*np.exp(-(ring/.75)**2)*(ln(P-v3(*lerp(t[0], t[1], .30))) < 30)
        warp = P+5*np.stack([noise(P, .06, 5), noise(P, .06, 6), noise(P, .06, 8)], -1)
        def fold(fr, sd, w): return np.exp(-(noise(warp, fr, sd)/w)**2)*np.clip(noise(P, fr*.9, sd+40)*2.2+.35, 0, 1)
        creased = np.exp(-(ln(P-v3(*lerp(t[1], s.j['index'][0], .4)))/24)**2)+.8*np.exp(-((lon-6)/15)**2)+.22
        d = d+creased*(.85*fold(.075, s.seed, .16)+.5*fold(.15, s.seed+1, .18))+.35*noise(P, .07, s.seed+3)
        w = P-v3(*s.w); a = w@v3(*s.fore); strap = np.clip(1.2-np.abs(a-9)/9.5, 0, .2)/.2; d = d-1.5*strap*(ln(w) < 50)
        d = np.maximum(d, a-12); return s.pressed(d, P, .3)
    def ring(s, P):
        t = s.j['thumb']; return (P-v3(*lerp(t[0], t[1], .30)))@v3(*unit(t[1]-t[0]))+.25*((P-v3(*t[0]))@v3(*s.back))
    def stitches(s, path):
        """Thread either side of the seam round the thumb, laid on the finished glove."""
        t = s.j['thumb']; o = lerp(t[0], t[1], .30); ax = unit(t[1]-t[0]); e1 = unit(s.lat-ax*(s.lat@ax)); e2 = np.cross(ax, e1); V = []; T = []; n = 0; f = s.glove
        for off in (2.1,):
            th = np.linspace(-np.pi, np.pi, 1400, endpoint=False); far = (o+np.outer(np.cos(th), e1)*30+np.outer(np.sin(th), e2)*30).astype(F); d = -(far-v3(*o)); d /= ln(d)[:, None]; P = far.copy()
            axn = ax+.25*s.back
            for _ in range(60):
                P = P+d*np.clip(run(f, P), -1, 4)[:, None]*.8; P = P-((s.ring(P)-off)/(ax@axn))[:, None]*v3(*ax)
            ok = (np.abs(run(f, P)) < .3) & (ln(P-v3(*o)) < 34); seg = ln(np.roll(P, -1, 0)-P); arc = np.concatenate([[0], np.cumsum(seg)[:-1]])
            for a in np.arange(0, arc[-1]-3, 3.3):
                i, j = np.searchsorted(arc, a), np.searchsorted(arc, a+2.15); j = min(j, len(P)-1)
                if not (ok[i:j+1].all()) or ln(P[j]-P[i]) > 3 or i == j: continue
                A, B = P[i], P[j]; nn = grad(f, np.stack([(A+B)/2]), .4)[0]; dr = unit(B-A); sd = np.cross(nn, dr); m = 6
                rows = [(A, .05, .02), (A+dr*.35, .30, .22), ((A+B)/2, .36, .34), (B-dr*.35, .30, .22), (B, .05, .02)]; k0 = n
                for c, w, h in rows:
                    for q in range(m):
                        an = 2*np.pi*q/m; V.append((c+sd*np.cos(an)*w+nn*(np.sin(an)*h+.12), sd*np.cos(an)+nn*np.sin(an))); n += 1
                for r_ in range(4):
                    for q in range(m): a0, a1 = k0+r_*m+q, k0+r_*m+(q+1) % m; T += [(a0, a1, a1+m), (a0, a1+m, a0+m)]
        v = np.array([x[0] for x in V], F); nn = np.array([x[1] for x in V], F); nn /= ln(nn)[:, None]; T = np.array(T, np.int32)
        c = np.cross(v[T[:, 1]]-v[T[:, 0]], v[T[:, 2]]-v[T[:, 0]]); T = T if (c*nn[T[:, 0]]).sum(-1).mean() > 0 else T[:, ::-1]
        save(path, v, nn, np.stack([np.full(len(v), .8), np.zeros(len(v)), np.zeros(len(v)), np.ones(len(v))], 1).astype(F), T)
    def sleeve(s, P):
        w = P-v3(*s.w); a = w@v3(*s.fore); r = np.sqrt((w@v3(*s.lat)/1.08)**2+(w@v3(*s.back)*1.05)**2) if 0 else ln(w-a[:, None]*v3(*s.fore))
        th = np.arctan2(w@v3(*unit(np.cross(s.fore, s.back))), w@v3(*s.back)); q = np.stack([np.cos(th)*2.1, np.sin(th)*2.1, a*.075], -1).astype(F)
        q[:, 2] += .9*noise(q, .9, s.seed+20); f = 1-np.abs(noise(q, 1.0, s.seed+11)); f2 = 1-np.abs(noise(q*F(1.9), 1.0, s.seed+12))
        rad = s.cloth[0]+(a-5)*.085+3.2*(f-.6)*np.clip((a-7)/25, .15, 1)+1.7*(f2-.6)
        out = r-rad; hem = np.abs(a-13.5)-8.5; out = out-.8*np.clip(-hem/1.0, 0, 1)+.5*np.exp(-((a-22)/.6)**2)
        inn = r-(s.cloth[1]); return cmax(out*.85, np.maximum(5-a, a-230), 1.6)
def G(x, y, z): return turn(np.array([[x, y, z]], F), 'x', pistol.RAKE, (0, 4, -18))[0]
def gun(P): return np.minimum.reduce([pistol.frame(P), pistol.slide(P), pistol.levers(P), pistol.trigger(P), pistol.base(P)])
right = Hand(dict(index=[G(26, -11, 0), (24.5, -5, -44), (16, -10.5, -65.5), (-3, -11.5, -67)], middle=[G(27, -29, -2), G(25, -37, -50), G(-3, -39, -53), G(-22, -39, -39)],
    ring=[G(27.5, -48, 0), G(24.5, -56, -47), G(-1, -57, -53), G(-21, -56, -40)], little=[G(26, -66, 5), G(24, -74, -36), G(4, -75, -51), G(-14, -75, -49)],
    thumb=[(9, -27, 44), (-20, -1, 9), (-26, 8, -22), (-24.5, 13, -47)]), (20, -44, 80), (108, -100, 290), (1, .1, .15), gun, 1, thumb_back=(-1, .55, 0))
def under(P): return np.minimum(gun(P), np.minimum(right.glove(P), right.bare(P)))
left = Hand(dict(index=[G(-44, -22, -22), G(-28, -33, -64), G(-3, -38, -73.5), G(20, -39, -71)], middle=[G(-49, -41, -14), G(-32, -51, -63), G(-4, -56, -75), G(20, -57, -71)],
    ring=[G(-49, -60, -8), G(-32, -70, -54), G(-5, -74, -71), G(16, -75, -70)], little=[G(-45, -78, 2), G(-30, -87, -34), G(-11, -90, -50), G(6, -91, -57)],
    thumb=[(-40, -33, 40), (-36, -18, 1), (-29, -10, -31), (-25.5, -6, -59)]), (-53, -60, 74), (-160, -180, 260), (-1, .15, .1), under, 2, thumb_back=(-1, .7, 0))
def all_(P): return np.minimum.reduce([gun(P), right.glove(P), right.bare(P), left.glove(P), left.bare(P)])
def holding(P): return np.minimum(pistol.base(P), pistol.mag(P))
def L(d): return {k: [G(*p) for p in v] for k, v in d.items()}
# cupped under a magazine, pushing it home
load = Hand(L(dict(index=[(-14, -137, -38), (27, -128, -40), (30, -101, -38), (24.5, -81, -36)], middle=[(-16, -139, -19), (29, -129, -20), (32, -100, -19), (26, -80, -18)],
    ring=[(-17, -138, 0), (28, -129, 0), (31, -102, 0), (25.5, -83, 0)], little=[(-17, -135, 18), (22, -128, 18), (27, -107, 17), (24, -90, 16)],
    thumb=[(-60, -142, 6), (-37, -121, -22), (-28, -95, -30), (-25.5, -71, -33)])), G(-94, -152, 12), G(-215, -270, 220), G(0, -1, 0)-G(0, 0, 0), holding, 3, thumb_back=(-1, .1, .3))
def fore(P):  # what the cupped hand goes round: a rounded bar along z
    x, y = np.abs(P[:, 0]), np.abs(P[:, 1]); return rmax(cmax(x-19.5, y-19.5, 9), np.abs(P[:, 2])-55, 2)
cup = Hand(dict(index=[(-20, -30, -34), (26, -24, -39), (32, 1, -40), (25, 19, -40)], middle=[(-18, -33, -15), (28, -25, -20), (34, 3, -21), (26, 22, -21)],
    ring=[(-16, -33, 4), (28, -25, 0), (34, 2, -1), (26.5, 20, -1)], little=[(-14, -30, 22), (24, -24, 19), (30, -3, 18), (25, 13, 18)],
    thumb=[(-52, -30, 40), (-38, -14, 6), (-31, 9, -12), (-26.5, 24, -29)]), (-48, -57, 62), (-150, -190, 260), (-.45, -1, .1), fore, 4, thumb_back=(-1, .25, 0))
def with_load(P): return np.minimum.reduce([holding(P), load.glove(P), load.bare(P)])
def with_cup(P): return np.minimum.reduce([fore(P), cup.glove(P), cup.bare(P)])
def build(tag, h, world, tris=1.0):
    pts = np.concatenate([p for p in h.j.values()]); lo = np.minimum(pts.min(0), h.w)-24; hi = np.maximum(pts.max(0), h.w)+24
    make(tag+'_glove', h.glove, lo-10, hi+10, world, .8, int(60000*tris), False); h.stitches(tag+'_stitch')
    tips = np.concatenate([p[1:] for p in h.j.values()]); lo, hi = tips.min(0)-13, tips.max(0)+13
    make(tag+'_skin', h.bare, lo, hi, world, .5, int(26000*tris), False); make(tag+'_nails', h.nails, lo, hi, world, .3, int(5000*tris), False)
    far = h.w+h.fore*235; make(tag+'_sleeve', h.sleeve, np.minimum(h.w, far)-60, np.maximum(h.w, far)+60, world, 1.4, int(16000*tris), False)
if __name__ == '__main__':
    for tag, h, world in (('right', right, all_), ('left', left, all_), ('load', load, with_load), ('cup', cup, with_cup)):
        if len(sys.argv) < 2 or tag in sys.argv[1:]: build(tag, h, world)
