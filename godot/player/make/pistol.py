"""The pistol. An invented service pistol: no real model."""
from solid import *
RAKE = 17
def grip_frame(P): return turn(P, 'x', -RAKE, (0, 4, -18))     # local: y down the grip, z depth
def serr(P, z0, n, step, wide=1.1, lean=0.32, depth=1.0):
    t = P[:, 2]+lean*(P[:, 1]-27)-z0; k = np.clip(np.round(t/step), 0, n-1); return np.abs(t-k*step)-wide
def slide(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    prof = poly(x, y, [(-5, 13.5), (12.9, 13.5), (13.3, 20), (12.9, 32.5), (8.6, 40), (-5, 40)])
    d = cmax(prof, np.maximum(z-20, -168-z), 1.2)
    d = cmax(d, (-z-164)*0.45+(x-11.8)*0.89, 0.0)                         # nose narrows
    d = cmax(d, (-z-164)*0.55+(y-38)*0.83, 0.3)
    side = 12.15-x
    s = np.maximum(serr(P, -9, 6, 4.2), np.maximum(np.abs(y-26.5)-9.5, side)); d = cut(d, s, 0.7)
    s = np.maximum(serr(P, -151, 4, 4.2), np.maximum(np.abs(y-26.5)-9.5, side)); d = cut(d, s, 0.7)
    d = cut(d, np.maximum(np.abs(y-15.9)-0.55, np.maximum(12.3-x, z+22)), 0.2)          # a line along the bottom
    d = cut(d, cbox(P, (-7.4, 27.5, -84), (20, 60, -41), 1.0), 0.5)                      # ejection port, open to the right
    d = cut(d, cbox(P, (-5.2, 36.9, -146), (5.2, 50, -96), 0.6), 0.4)                    # flat with ribs on top
    rib = np.maximum(np.abs(((z+121)/3+0.5) % 1-0.5)*3-0.55, np.maximum(x-3.8, np.abs(y-36.6)-0.9)); d = np.minimum(d, np.maximum(rib, np.abs(z+121)-23))
    d = cut(d, rod(P, 'z', (0, 28, 0), 8.0, -200, -120, 0.1), 0.5); d = cut(d, rod(P, 'z', (0, 17.4, 0), 3.6, -200, -130, 0.1), 0.5)
    d = cut(d, cbox(P, (-4.6, 10, 4), (4.6, 35.5, 40), 0.6), 0.7)                       # hammer slot in the rear face
    d = cut(d, cbox(P, (-10.4, 10, 17.8), (10.4, 21, 40), 0.4), 0.4)                     # step in the rear face
    return d
def barrel(P):
    d = rod(P, 'z', (0, 28, 0), 7.2, -170.5, -80, 1.0); d = np.minimum(d, cbox(P, (-7.0, 17, -86), (9.6, 36.6, -42), 1.4))
    d = cut(d, rod(P, 'z', (0, 28, 0), 4.6, -300, -100, 0.1), 1.0)
    d = cut(d, cbox(P, (4, 30, -46), (12, 60, -30), 0.4), 0.3)
    return np.minimum(d, rod(P, 'z', (0, 17.4, 0), 3.2, -167.4, -120, 0.7))
def sights(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    r = cmax(poly(z, y, [(13.5, 39), (13.5, 46.6), (3, 46.6), (-4, 41.5), (-4, 39)]), x-10.6, 0.8); r = cut(r, np.maximum(x-1.9, 42.6-y), 0.3)
    r = cut(r, np.maximum(np.abs(((z-9)/1.5+0.5) % 1-0.5)*1.5-0.35, np.maximum(46.2-y, 1.9-x)), 0.1)
    f = cmax(poly(z, y, [(-152, 39), (-152.6, 46.4), (-156, 46.4), (-161, 41), (-161, 39)]), x-1.9, 0.4)
    return np.minimum(r, f)
def dots(P): return np.minimum(np.minimum(rod(P, 'z', (6, 44.4, 0), 1.15, 13, 13.75, 0.2), rod(P, 'z', (-6, 44.4, 0), 1.15, 13, 13.75, 0.2)), rod(P, 'z', (0, 44.6, 0), 1.1, -154, -151.9, 0.2))
def hammer(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    d = cmax(poly(z, y, [(6, 12), (17, 12), (20.5, 22), (26.5, 29.5), (27, 33), (23.5, 34), (18, 30.5), (14, 31), (6, 29)]), x-3.3, 0.9)
    k = np.abs((((y-z*0.9)/1.8)+0.5) % 1-0.5)*1.8-0.45
    d = cut(d, np.maximum(k, np.maximum(25.2-z, 27-y)), 0.2)
    return cut(d, rod(P, 'x', (0, 17.5, 12), 2.2, -9, 9, 0.2), 0.3)
def frame(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    top = cmax(poly(z, y, [(16, 13.2), (16, 4), (-6, -6), (-58, -4), (-64, 1.5), (-150, 1.5), (-153, 5), (-153, 13.2)]), x-12.6, 1.4)
    Q = grip_frame(P); q = np.stack([np.abs(Q[:, 0])-14.8-0.025*np.maximum(4-Q[:, 1]-85, 0), np.abs(Q[:, 2]+18.5)-24], -1); r = 9.0
    g = ln(np.maximum(q+r, 0))+np.minimum((q+r).max(-1), 0)-r; g = cmax(g, np.maximum(Q[:, 1]-6, -108-Q[:, 1]), 1.5)
    d = smin(top, g, 7)
    tail = cmax(poly(z, y, [(0, 13), (24, 11.8), (28.5, 9), (26, 5.5), (12, 0), (0, -12)]), x-10.5+np.maximum(z-8, 0)*0.14, 2.4); d = smin(d, tail, 5)
    guard = rmax(poly(z, y, [(-33, 6), (-33, -22), (-40, -26.5), (-77, -26), (-85, -20), (-89, 4), (-70, 6)])-1.0, x-6.4, 2.6)
    hole = poly(z, y, [(-41, -5), (-41, -16), (-46, -20.5), (-73, -20), (-78, -15), (-79, -5), (-74, -2), (-46, -2)])-1.0
    d = np.maximum(smin(d, guard, 3.5), np.where(x < 30, -rmax(hole, x-30, .1), 9))
    # rail under the nose
    s = np.maximum(np.abs(y-4.6)-1.3, np.maximum(10.6-x, z+92)); d = cut(d, s, 0.4)
    for zc in (-101, -111, -121, -131, -141): d = cut(d, np.maximum(np.abs(z-zc)-2.0, 3.6-y), 0.4)
    for c in ((8.5, -39), (6.5, -52)): d = cut(d, np.abs(np.hypot(z-c[1], y-c[0])-2.3)-0.35, 0.1)
    d = cut(d, np.maximum(np.minimum(np.abs(((Q[:, 1]+Q[:, 2])/5.2+.5) % 1-.5), np.abs(((Q[:, 1]-Q[:, 2])/5.2+.5) % 1-.5))*5.2*0.707-.45, np.maximum(14.2-x, np.maximum(Q[:, 1]+14, -100-Q[:, 1]))), 0.35)
    return d
def levers(P):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    stop = cmax(poly(z, y, [(-20, 7), (-22, 12.6), (-34, 13.2), (-58, 10.8), (-60, 6), (-50, 5), (-36, 7.6), (-30, 5)]), np.abs(x+13.6)-1.5, 0.6)
    k = np.abs(((z/1.9)+0.5) % 1-0.5)*1.9-0.4; stop = cut(stop, np.maximum(k, np.maximum(x+14.5, np.abs(z+28)-6)), 0.15)
    safe = cmax(poly(z, y, [(8.5, 5.5), (7.5, 11), (2, 12.4), (-13, 14.6), (-15, 11), (-4, 6.8), (2, 4.2)]), np.abs(x+14.4)-2.1, 0.8)
    k = np.abs((((z+y*0.3)/2.0)+0.5) % 1-0.5)*2.0-0.45; safe = cut(safe, np.maximum(k, np.maximum(x+15.6, np.abs(z+8)-6.5)), 0.2)
    pin = rod(P, 'x', (0, 8.2, 4.5), 3.4, -16.9, -12, 0.6); down = rod(P, 'x', (0, 8.3, -74), 4.0, -14.9, -12, 0.6); down = cut(down, np.maximum(np.abs(y-8.3)-0.7, x+14.1), 0.2)
    rel = rod(P, 'x', (0, -9.5, -34), 4.4, -16.6, 16, 0.8)
    return np.minimum.reduce([stop, safe, pin, down, rel])
def trigger(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    c = np.hypot(z+70, y+11); d = np.maximum(np.abs(c-17.6)-2.6, np.maximum(-18.5-y, y-1)); d = np.maximum(d, -60-z); d = cmax(d, x-3.7, 1.0)
    return cut(d, np.maximum(x-1.4, 16.2-c)*0+np.maximum(np.abs(x-1.9)-0.3, c-15.8), 0.1)
def lamp(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; c = (0, -11.5, 0)
    d = rod(P, 'z', c, 10.2, -132, -92, 1.5); d = np.minimum(d, rod(P, 'z', c, 12.6, -152, -128, 1.8))
    fins = np.maximum(np.abs(((z+139)/3.4+.5) % 1-.5)*3.4-.7, np.abs(z+137)-6); d = cut(d, np.maximum(fins, 11.6-np.hypot(x, y+11.5)), 0.3)
    d = smin(d, cbox(P, (-10.8, -9, -134), (10.8, 2.6, -95), 1.4), 1.5)
    d = np.minimum(d, cbox(P, (-8.4, -17.5, -93.5), (8.4, -5, -84.5), 2.2)); d = cut(d, cbox(P, (-5, -15, -86), (5, -8, -80), 0.5), 0.4)
    d = np.minimum(d, rod(P, 'x', (0, -1.6, -114), 5.2, -14.4, 13, 1.0)); d = cut(d, np.maximum(np.abs(y+1.6)-0.8, np.maximum(P[:, 0]+13.2, np.abs(z+114)-9)), 0.2)
    k = np.arctan2(y+1.6, z+114)/(2*np.pi)*20; d = cut(d, np.maximum(np.abs((k+.5) % 1-.5)-.2, np.maximum(4.8-np.hypot(y+1.6, z+114), np.abs(z+114)-9)), 0.1)
    return cut(d, rod(P, 'z', c, 10.4, -160, -149.5, 0.2), 0.8)
def lens(P): return egg(P, (0, -11.5, -148.0), (10.4, 10.4, 2.6))
def mag(P):
    Q = grip_frame(P); x = np.abs(Q[:, 0]); y = Q[:, 1]
    d = cmax(rmax(x-11, np.abs(Q[:, 2]+19)-16.5, 4), np.maximum(y+4, -106-y), 1.0); d = cut(d, cbox(Q, (-8.0, -14, -36), (8.0, 9, -4), 1), 0.4)
    for k in range(6): d = cut(d, np.maximum(np.hypot(y+34+k*11, Q[:, 2]+10)-1.6, 10.2-x), 0.2)
    return d
def base(P):
    Q = grip_frame(P); return cmax(rmax(np.abs(Q[:, 0])-15.4, np.abs(Q[:, 2]+19)-25, 8), np.abs(Q[:, 1]+113.5)-6.0+np.maximum(-Q[:, 2]-34, 0)*0.12, 1.6)
def topround(P):
    Q = grip_frame(P); return np.maximum(np.hypot(Q[:, 0], Q[:, 1]+6.0)-4.9, np.abs(Q[:, 2]+14.5)-9)
def topbullet(P):
    Q = grip_frame(P); return egg(Q, (0, -6.0, -23), (4.5, 4.5, 11))
def whole(P): return np.minimum.reduce([slide(P), frame(P), lamp(P), levers(P), sights(P), hammer(P)])
if __name__ == '__main__':
    only = sys.argv[1:]
    A = (-24, -124, -176); B = (24, 52, 34)
    for name, f, lo, hi, vox, tris in (
        ('pistol_slide', slide, (-16, 11, -172), (16, 43, 24), 0.38, 34000), ('pistol_barrel', barrel, (-12, 11, -174), (12, 40, -36), 0.6, 5000), ('pistol_sights', sights, (-13, 36, -164), (13, 49, 17), 0.4, 5000),
        ('pistol_dots', dots, (-9, 41, -156), (9, 47, 15), 0.25, 1200), ('pistol_hammer', hammer, (-6, 8, 2), (6, 38, 30), 0.4, 4000), ('pistol_frame', frame, (-20, -118, -158), (20, 18, 36), 0.55, 34000),
        ('pistol_levers', levers, (-19, -16, -80), (18, 17, 12), 0.4, 8000), ('pistol_trigger', trigger, (-6, -26, -62), (6, 4, -46), 0.5, 2500), ('pistol_lamp', lamp, (-17, -27, -156), (17, 6, -80), 0.5, 15000),
        ('pistol_lens', lens, (-13, -24, -153), (13, 1, -143), 0.8, 600), ('pistol_mag', mag, (-18, -122, -60), (18, 14, 50), 0.7, 5000), ('pistol_base', base, (-20, -130, -40), (20, -90, 50), 0.7, 2500),
        ('pistol_round', topround, (-7, -8, -40), (7, 6, 6), 0.5, 1200), ('pistol_bullet', topbullet, (-7, -6, -60), (7, 12, -15), 0.5, 1200)):
        if only and not any(o in name for o in only): continue
        make(name, f, lo, hi, f if 'mag' in name or 'round' in name or 'bullet' in name else whole, vox, tris)
