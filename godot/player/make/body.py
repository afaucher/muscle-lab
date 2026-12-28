"""The player's own body: what you see when you look down, and what a camera beside you sees. Standing, arms a little out. Millimetres, x right, y up, -z forward, floor at 0.
Writes one file per piece with bone weights: python3 body.py, then pack_body.gd"""
from solid import *
import solid, sys
OUTB = '/home/claude/pbuild/body'
J = dict(pelvis=(0, 930, 12), chest=(0, 1120, 14), neck=(0, 1405, 22))
for s, n in ((1, 'r'), (-1, 'l')):
    J |= {f'upper_{n}': (s*178, 1362, 20), f'fore_{n}': (s*292, 1105, 34), f'hand_{n}': (s*372, 870, -18), f'thigh_{n}': (s*92, 905, 12), f'shin_{n}': (s*100, 490, 2), f'foot_{n}': (s*106, 88, 24), f'toe_{n}': (s*116, 30, -130)}
SEG = [('pelvis', (0, 960, 12), (0, 900, 12)), ('chest', (0, 1150, 14), (0, 1370, 18)), ('neck', (0, 1470, 14), (0, 1600, 0))]
for n in 'rl': SEG += [(f'upper_{n}', J[f'upper_{n}'], J[f'fore_{n}']), (f'fore_{n}', J[f'fore_{n}'], J[f'hand_{n}']), (f'thigh_{n}', J[f'thigh_{n}'], J[f'shin_{n}']), (f'shin_{n}', J[f'shin_{n}'], J[f'foot_{n}']), (f'foot_{n}', J[f'foot_{n}'], J[f'toe_{n}'])]
BONES = [s[0] for s in SEG]
def seg(P, a, b): a = v3(*a); b = v3(*b); t = np.clip(((P-a)@(b-a))/((b-a)@(b-a)), 0, 1); return ln(P-a-t[:, None]*(b-a)), t
def folds(P, along, big, seed, stretch=.35, f=.016):   # cloth: ridges that run round the limb where it bends, softer elsewhere
    q = P*np.array([f*stretch, f, f*stretch], F)*along; q = q+F(.6)*np.stack([noise(P, .006, seed+3), noise(P, .008, seed+4), noise(P, .006, seed+5)], -1)
    return big*((1-np.abs(noise(q, 1.0, seed)))-.62)+big*.4*((1-np.abs(noise(q*F(2.1), 1.0, seed+1)))-.62)
def near(P, c, r): return np.exp(-((P-v3(*c))**2).sum(-1)/(r*r))
def trunk(P, g=0):
    d = smin(egg(P, (0, 1230, 14), (160+g, 200+g, 112+g)), cone(P, (-138, 1352, 22), (138, 1352, 22), 58+g, 58+g), 70)
    d = smin(d, egg(P, (0, 1050, 12), (143+g, 190+g, 104+g)), 60); d = smin(d, egg(P, (0, 925, 16), (166+g, 130+g, 118+g)), 60)
    return smin(d, cone(P, (0, 1380, 24), (0, 1440, 14), 66+g, 60+g), 40)
def arm(P, s, g=0):
    n = 'r' if s > 0 else 'l'; a, b, c = J[f'upper_{n}'], J[f'fore_{n}'], J[f'hand_{n}']
    return smin(cone(P, a, b, 62+g, 49+g), cone(P, b, c, 49+g, 35+g), 18)
def jacket(P):
    d = trunk(P, 6); f = folds(P, 1.0, 5.0, 31)*np.clip((1190-P[:, 1])/140, .15, 1)
    for s in (1, -1):
        n = 'r' if s > 0 else 'l'; a = arm(P, s, 3)-folds(P, 1.25, 6.0, 41+s)*np.clip(.35+near(P, J[f'fore_{n}'], 95)+.6*near(P, J[f'upper_{n}'], 70), 0, 1); w = P-v3(*J[f'hand_{n}']); up = unit(np.subtract(J[f'fore_{n}'], J[f'hand_{n}'])); h = w@v3(*up)
        a = a-2.5*np.clip(1-np.abs(h-14)/14, 0, 1)**.3; a = smax(a, -h, 3); d = smin(d, a, 34)
    d = d-f; hem = P[:, 1]-(918+6*np.sin(P[:, 0]*.03)); d = d-3*np.clip(1-np.abs(hem-16)/16, 0, 1)**.3; d = smax(d, -hem, 4)
    r = np.hypot(P[:, 0]/1.05, P[:, 2]-14-(1440-P[:, 1])*.15); d = smax(d, -np.maximum(r-61, 1385-P[:, 1]), 6); d = smax(d, P[:, 1]-1462-(P[:, 2]-10)*.16, 5)     # collar, open at the top
    z = np.abs(P[:, 0]+1)-3.2; fr = np.where(P[:, 2] < 0, 0, 60); return np.minimum(smax(d, -np.maximum(z+fr-2.0, -(d+3.0)), 1.5), np.maximum(np.maximum(z-.6, np.abs(d+1.0)-1.6), fr))        # the zip
def vest(P):
    t = trunk(P, 0); shell = np.maximum(t-26, -(t-8)); y = P[:, 1]; x = np.abs(P[:, 0]); d = smax(smax(shell, y-(1322-np.maximum(x-60, 0)*.55), 6), 1085-y, 6); d = smax(d, -np.maximum(x-40-1000*(P[:, 2] > 0), 1262-y), 8); d = smax(d, x-150, 8)
    strap = np.maximum(np.maximum(t-20, -(t-6)), np.maximum(np.abs(x-88)-21, 1290-y)); d = np.minimum(d, rmax(strap, -y, 0))
    side = np.maximum(np.maximum(t-19, -(t-6)), np.abs(y-1130)-24); d = np.minimum(d, side)
    for k in range(4): d = d+1.6*np.exp(-((y-(1120+k*42))/1.6)**2)*(np.abs(t-26) < 8)               # webbing lines
    return d
def pouches(P):
    d = None
    for i, x in enumerate((-86, -8, 70)):
        c = (x, 1138, -128+abs(x+8)*.17); Q = turn(P-v3(*c), 'y', -(x+8)*.28); b = rmax(box(Q, (-33, -62, -17), (33, 48, 20), 9), -Q[:, 1]-60, 4)-1.2*noise(Q, .05, 5+i)
        flap = box(Q, (-35, 14, -22), (35, 56, 22), 7); st = ball(Q, (0, 26, -21), 5.5); e = np.minimum(np.minimum(b, flap), st); d = e if d is None else np.minimum(d, e)
    Q = P-v3(104, 1262, -96); Q = turn(Q, 'y', -28); radio = box(Q, (-20, -46, -14), (20, 40, 16), 5); return np.minimum(d, np.minimum(radio, rod(Q, 'y', (-10, 0, 2), 4, 36, 96, 2)))
def belt(P):
    t = trunk(P, 0); return smax(np.maximum(t-13, -(t-2)), np.abs(P[:, 1]-958)-19, 3)
def buckle(P):
    Q = P-v3(0, 958, -112); return np.minimum(cut(cbox(Q, (-25, -21, -8), (25, 21, 4), 3), cbox(Q, (-15, -12, -20), (15, 12, 20), 2), 1), cbox(Q, (-3, -17, -8), (3, 17, 0), 1))
def leg(P, s, g=0):
    n = 'r' if s > 0 else 'l'; a, b, c = J[f'thigh_{n}'], J[f'shin_{n}'], J[f'foot_{n}']
    return smin(smin(cone(P, a, b, 84+g, 60+g), cone(P, b, np.add(c, (0, 95, -4)), 60+g, 55+g), 20), egg(P, np.add(b, (s*2, -130, 26)), (54+g, 110+g, 52+g)), 20)
def trousers(P):
    d = smax(egg(P, (0, 925, 18), (166, 128, 118)), P[:, 1]-968, 4); w = 0
    for s in (1, -1):
        n = 'r' if s > 0 else 'l'; k = J[f'shin_{n}']; am = np.clip(.3+1.0*near(P, (k[0], k[1], 60), 95)+.9*near(P, (k[0], 235, 20), 75)+.8*near(P, (s*50, 890, -70), 80), 0, 1.2); l = leg(P, s, 5)-folds(P, 1.0, 7.0, 61+s)*am
        l = l-7*near(P, (k[0], 238, 20), 70); l = smax(l, 205-P[:, 1], 6)
        Q = turn(P-v3(s*176, 700, 6), 'y', s*4); pk = box(Q, (-16, -92, -62), (14, 82, 62), 10)-1.5*noise(Q, .03, 9); fl = box(Q, (-19, 46, -65), (18, 86, 65), 6); l = smin(l, np.minimum(pk, fl), 5)
        d = smin(d, l, 26)
    return d
def pads(P):
    d = None
    for s, n in ((1, 'r'), (-1, 'l')):
        k = J[f'shin_{n}']; e = egg(P, (k[0], k[1]+2, k[2]-6), (66, 88, 84)); c = smax(smax(e, -(e+9), 3), P[:, 2]-(k[2]-30), 4); c = c-1.5*np.clip(1-np.abs(np.hypot((P[:, 0]-k[0])/40, (P[:, 1]-k[1])/56)-1)*8, 0, 1)
        for y in (-44, 44): c = np.minimum(c, np.maximum(np.abs(np.hypot((P[:, 0]-k[0])/69, (P[:, 2]-k[2])/69)-1)*69-3, np.abs(P[:, 1]-k[1]-y)-10))
        d = c if d is None else np.minimum(d, c)
    return d
def boot(P, s, g=0):
    n = 'r' if s > 0 else 'l'; Q = turn(P-v3(s*106, 0, 24), 'y', -s*6); Q = Q*np.array([s, 1, 1], F)
    shaft = cone(Q, (0, 250, -4), (0, 110, 0), 53+g, 47+g); heel = egg(Q, (0, 58, 22), (39+g, 58+g, 48+g)); mid = cone(Q, (0, 88, -14), (3, 52, -92), 43+g, 38+g); toe = egg(Q, (4, 38, -128), (46+g, 38+g, 56+g))
    d = smin(smin(smin(shaft, heel, 26), mid, 26), toe, 24); d = smax(d, Q[:, 1]-262, 5); return smax(d, 18-Q[:, 1], 3), Q
def boots(P):
    o = None
    for s in (1, -1):
        d, Q = boot(P, s); crease = np.exp(-((Q[:, 2]+72)/26)**2)*np.clip((Q[:, 1]-50)/30, 0, 1); d = d-1.6*np.cos((Q[:, 2]+.35*Q[:, 1])*.36)*crease-1.2*noise(Q, .03, 3)
        tongue = np.maximum(np.abs(Q[:, 0])-17, np.abs(d)-3); d = np.where((Q[:, 2] < 0) & (Q[:, 1] > 75), np.minimum(d, d+1.5+0*tongue), d); d = d+2.2*np.exp(-((np.abs(Q[:, 0])-19)/1.8)**2)*((Q[:, 2] < 5) & (Q[:, 1] > 72))
        d = d-3.0*np.clip(1-np.abs(Q[:, 1]-250)/9, 0, 1)**.4; cap = np.exp(-((Q[:, 2]+97)/1.6)**2)*(Q[:, 1] > 20); d = d+1.4*cap; o = d if o is None else np.minimum(o, d)
    return o
def laces(P):
    o = None
    for s in (1, -1):
        d, Q = boot(P, s); y = Q[:, 1]
        for k in range(7):
            t = 88+k*24; a = np.abs(np.abs(Q[:, 0])*.35*(1 if k % 2 else -1)+(y-t)+Q[:, 2]*.25+8); e = np.hypot(a, d-1.5)-2.6; e = np.maximum(e, np.maximum(np.abs(Q[:, 0])-22, Q[:, 2])); o = e if o is None else np.minimum(o, e)
    return o
def soles(P):
    o = None
    for s in (1, -1):
        d, Q = boot(P, s, 5); out = np.minimum.reduce([egg(Q, (0, 40, 22), (45, 70, 54)), cone(Q, (0, 40, 0), (4, 40, -110), 41, 49), egg(Q, (4, 40, -128), (52, 60, 62))]); y = Q[:, 1]; e = cmax(out+4, np.abs(y-13)-13, 2); e = smax(e, -(np.hypot(y+2, (Q[:, 2]+26))-15), 2)
        tr = np.maximum(np.abs(((Q[:, 2]+400) % 20)-10)-3.2, y-7); e = np.maximum(e, -tr); o = e if o is None else np.minimum(o, e)
    return o
def head(P, g=0):
    d = smin(egg(P, (0, 1590, 2), (76+g, 98+g, 95+g)), egg(P, (0, 1530, -34), (58+g, 62+g, 58+g)), 40); d = smin(d, cone(P, (0, 1400, 30), (0, 1510, 14), 60+g, 57+g), 26); d = smin(d, egg(P, (0, 1546, -98), (13+g, 24+g, 20+g)), 20)
    for s in (1, -1): d = smin(d, egg(P, (s*78, 1556, 12), (9+g, 27+g, 17+g)), 9); d = smax(d, -egg(P, (s*31, 1571, -99), (22, 13, 14)), 12)
    return d
def slit(P): return np.maximum(np.maximum(np.abs(P[:, 1]-1572)-17-.0*P[:, 0], np.abs(P[:, 0])-58), P[:, 2]+40)
def mask(P):
    d = head(P, 4)-1.1*(1-np.abs(noise(P*np.array([.018, .05, .018], F), 1., 3)))*np.clip((1530-P[:, 1])/60, 0, 1); return smax(smax(d, -smax(slit(P)+0, -20-P[:, 1]*0, 0), 3), 1395-P[:, 1], 3)
def face(P): return np.maximum(head(P, 0), np.maximum(slit(P)-9, -slit(P)*0-1e3))
def eyes(P): return np.minimum(ball(P, (31, 1572, -78), 12), ball(P, (-31, 1572, -78), 12))
def fists(P):   # simple gloved hands, for when you are seen from outside with nothing better in them
    d = None
    for s, n in ((1, 'r'), (-1, 'l')):
        h = np.array(J[f'hand_{n}'], float); up = unit(np.subtract(J[f'fore_{n}'], h)); d1 = smin(cone(P, h+up*30, h-up*38, 32, 36), egg(P, h-up*70, (40, 38, 42)), 16); d = d1 if d is None else np.minimum(d, d1)
    return d
PIECES = dict(jacket=(jacket, 'cloth', (-450, 800, -200), (450, 1500, 220), 3.0, 24000), vest=(vest, 'web', (-230, 1040, -190), (230, 1440, 200), 2.2, 15000), pouches=(pouches, 'web', (-160, 1050, -190), (170, 1380, -40), 2.0, 8000),
    belt=(belt, 'leather', (-200, 920, -150), (200, 1000, 170), 2.0, 7000), buckle=(buckle, 'steel', (-32, 930, -128), (32, 986, -98), 1.0, 1500), trousers=(trousers, 'trousers', (-240, 160, -160), (240, 1000, 180), 3.0, 20000), pads=(pads, 'polymer', (-190, 370, -130), (190, 610, 110), 2.6, 7000),
    boots=(boots, 'leather', (-200, 0, -190), (200, 280, 130), 2.0, 14000), laces=(laces, 'thread', (-150, 60, -120), (150, 260, 20), 1.4, 5000), soles=(soles, 'polymer', (-200, -4, -200), (200, 34, 130), 2.0, 7000),
    mask=(mask, 'knit', (-110, 1380, -140), (110, 1710, 130), 2.4, 8000), face=(face, 'skin', (-80, 1530, -140), (80, 1615, 0), 1.4, 4000), eyes=(eyes, 'eye', (-50, 1555, -95), (50, 1590, -60), 1.0, 1200), fists=(fists, 'leather', (-450, 740, -110), (450, 920, 80), 2.0, 8000))
def world(P):
    d = np.minimum.reduce([trunk(P, 6), arm(P, 1, 3), arm(P, -1, 3), leg(P, 1, 5), leg(P, -1, 5), boot(P, 1)[0], boot(P, -1)[0], head(P, 3)]); return d
def weights(v, name):
    D = np.stack([seg(v, a, b)[0] for _, a, b in SEG], 1); r = np.array([110, 120, 80]+[58, 45, 80, 58, 45]*2, F); D = D-r*.6; right = v[:, 0] > 0
    for i, b in enumerate(BONES):
        if b.endswith('_r'): D[:, i] += np.clip(-v[:, 0]*2, 0, 400)
        if b.endswith('_l'): D[:, i] += np.clip(v[:, 0]*2, 0, 400)
    only = dict(vest=['chest'], pouches=['chest'], belt=['pelvis'], buckle=['pelvis'], mask=['neck'], face=['neck'], eyes=['neck'], boots=['foot_r', 'foot_l', 'shin_r', 'shin_l'], soles=['foot_r', 'foot_l'], laces=['foot_r', 'foot_l', 'shin_r', 'shin_l'], pads=['shin_r', 'shin_l', 'thigh_r', 'thigh_l'], trousers=['pelvis', 'thigh_r', 'thigh_l', 'shin_r', 'shin_l'], jacket=['pelvis', 'chest', 'upper_r', 'upper_l', 'fore_r', 'fore_l'], fists=['fore_r', 'fore_l']).get(name)
    for i, b in enumerate(BONES):
        if only and b not in only: D[:, i] = 1e4
    if name == 'jacket':
        for i, b in enumerate(BONES):
            if b.startswith('upper'): D[:, i] += np.clip((150-np.abs(v[:, 0]))*2.0, 0, 400)
    W = np.exp(-np.clip(D-D.min(1, keepdims=True), 0, 200)/14.0); o = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, o, 1); return o.astype('<i4'), (w/w.sum(1, keepdims=True)).astype('<f4')
if __name__ == '__main__':
    import json
    for name, (f, ink, lo, hi, vox, tris) in PIECES.items():
        if len(sys.argv) > 1 and name not in sys.argv[1:]: continue
        t0 = time.time(); v, t = mesh(f, lo, hi, vox, tris); t = facing(v, t, f); n = grad(f, v, vox*.5).astype(F); c = shade(v, n, f, world if name not in ('pouches', 'vest') else lambda P: np.minimum(trunk(P, 6), f(P))); b, w = weights(v, name)
        with open(f'{OUTB}/{name}.bin', 'wb') as o: o.write(struct.pack('<ii', len(v), len(t)*3)); o.write((v/1000).astype('<f4').tobytes()); o.write(n.astype('<f4').tobytes()); o.write((c*255).astype(np.uint8).tobytes()); o.write(t[:, ::-1].astype('<i4').tobytes()); o.write(b.tobytes()); o.write(w.tobytes())
        print(name, len(v), len(t), '%.0fs' % (time.time()-t0), flush=True)
    json.dump(dict(bones=[dict(n=s[0], at=[x/1000 for x in J[s[0]]]) for s in SEG], inks={k: p[1] for k, p in PIECES.items()}), open(f'{OUTB}/body.json', 'w'))
