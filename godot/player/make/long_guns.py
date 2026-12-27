"""The stubby machine gun and the pump shotgun. Invented. Both use the pistol's grip and trigger so the same right hand fits; the left hand goes round a 39 mm bar."""
from solid import *
import pistol
from pistol import grip_frame, trigger
MG_FORE = (0, 20, -218); SG_FORE = (0, 14, -205)
def grip(P):
    Q = grip_frame(P); q = np.stack([np.abs(Q[:, 0])-14.6, np.abs(Q[:, 2]+18.5)-24], -1); r = 9.0
    g = ln(np.maximum(q+r, 0))+np.minimum((q+r).max(-1), 0)-r; g = cmax(g, np.maximum(Q[:, 1]-6, -112-Q[:, 1]), 2.0)
    k = np.abs(((Q[:, 1]/5.2)+.5) % 1-.5)*5.2-.7; return cut(g, np.maximum(k, np.maximum(13.6-np.abs(Q[:, 0]), np.maximum(Q[:, 1]+16, -100-Q[:, 1]))), .4)
def guard(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    g = rmax(poly(z, y, [(-33, 6), (-33, -22), (-40, -26.5), (-77, -26), (-85, -20), (-89, 4), (-70, 6)])-1.0, x-6.4, 2.6)
    return g, rmax(poly(z, y, [(-41, -5), (-41, -16), (-46, -20.5), (-73, -20), (-78, -15), (-79, -5), (-74, -2), (-46, -2)])-1.0, x-30, .1)
def rail(P, z0, z1, y0, step=5.2):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    d = cmax(poly(x, y, [(-5, y0-1), (7.5, y0-1), (7.5, y0+1.6), (10.4, y0+3.6), (10.4, y0+5), (8.6, y0+6.6), (-5, y0+6.6)]), np.abs(z-(z0+z1)/2)-abs(z1-z0)/2, .5)
    k = np.abs(((z-z0)/step+.5) % 1-.5)*step-1.35; return cut(d, np.maximum(k, y0+3.4-y), .35)
def pins(P, d, cs, side=13.0):
    for y0, z0, r in cs: d = cut(d, np.maximum(np.abs(np.hypot(P[:, 2]-z0, P[:, 1]-y0)-r)-.35, side-np.abs(P[:, 0])), .1)
    return d
# ---- machine gun
def mg_lower(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    d = cmax(poly(z, y, [(30, 15), (30, 5), (10, -4), (-40, -5), (-92, -3), (-92, -26), (-97, -31), (-140, -31), (-146, -26), (-150, 15)]), x-14.0-np.clip((-z-88)/4, 0, 1)*2.0, 1.6)
    d = smin(d, grip(P), 6); g, h = guard(P); d = np.maximum(smin(d, g, 3), -h)
    d = cut(d, np.maximum(np.abs(((y+13)/4.6+.5) % 1-.5)*4.6-.8, np.maximum(15.2-x, np.maximum(np.abs(y+13)-12, np.abs(z+119)-17))), .4)
    d = cut(d, cbox(P, (-11.6, -60, -140), (11.6, 0, -98), .3), 1.0)
    return pins(P, d, ((6, 18, 2.6), (7, -84, 2.8), (3, -40, 2.2)))
def mg_upper(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    d = cmax(poly(x, y, [(-5, 15), (14.6, 15), (15.4, 22), (15.4, 38), (10.5, 47), (-5, 47)]), np.maximum(z-31, -156-z), 1.4)
    d = cut(d, cbox(P, (8, 25.5, -128), (30, 39, -72), 1.0), .6)
    d = cut(d, np.maximum(np.abs(y-33.5)-2.2, np.maximum(P[:, 0]+13.2, np.abs(z+70)-46)), .4)          # slot for the bolt handle, left
    d = cut(d, np.maximum(np.abs(y-20.5)-.6, np.maximum(14.4-x, np.abs(z+60)-86)), .2)
    s = np.maximum(np.abs(((z-16)/5+.5) % 1-.5)*5-1.1, np.maximum(14.3-x, np.maximum(np.abs(y-31)-7, np.abs(z-16)-11))); d = cut(d, s, .5)
    d = cut(d, np.maximum(rod(P, 'z', (0, 31, 0), 9.5, 28.5, 40, .2), -rod(P, 'z', (0, 31, 0), 6.5, 20, 40, .2)), .4)
    d = np.minimum(d, rail(P, 22, -150, 47))
    return pins(P, d, ((26, -146, 2.6), (41.5, -20, 1.6), (41.5, -146, 1.6)), 9)
def mg_sights(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    a = cmax(poly(z, y, [(16, 52), (16, 58), (12, 64), (2, 64), (-6, 57), (-6, 52)]), x-10.5, 1.2); a = cut(a, np.maximum(x-3.2, 59-y), .5)
    b = cmax(poly(z, y, [(-128, 52), (-128, 57), (-133, 64), (-139, 64), (-144, 57), (-144, 52)]), x-9.0, 1.0); b = cut(b, np.maximum(x-5.5, 56-y), .4)
    return np.minimum(np.minimum(a, b), rod(P, 'y', (0, 0, -136), 1.3, 54, 63.4, .3))
def mg_dots(P): return np.minimum.reduce([rod(P, 'z', (6.6, 61.2, 0), 1.2, 11, 13.6, .2), rod(P, 'z', (-6.6, 61.2, 0), 1.2, 11, 13.6, .2), rod(P, 'z', (0, 62, 0), .9, -135, -134.3, .2)])
def mg_bolt(P):
    d = cbox(P, (-12.4, 31.8, -54), (0, 35.2, -34), .5); d = np.minimum(d, rod(P, 'x', (0, 33.5, -44), 4.6, -34, -17, 1.4))
    k = np.maximum(np.abs(((P[:, 0]+26)/2.6+.5) % 1-.5)*2.6-.5, 4.0-np.hypot(P[:, 1]-33.5, P[:, 2]+44)); return cut(np.minimum(d, rod(P, 'x', (0, 33.5, -44), 2.8, -20, -8, .3)), np.maximum(k, np.abs(P[:, 0]+26)-6), .2)
def mg_port(P): return cbox(P, (4, 26.5, -126), (13.4, 38, -74), .6)
def mg_fore(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1]-20, P[:, 2]
    d = cmax(cmax(x-18.6, np.abs(y)-19, 9), np.maximum(z+156, -276-z), 1.6)
    for zc in range(-268, -160, 18):
        s = np.maximum(np.hypot(np.maximum(np.abs(z-zc)-3.6, 0), y-1)-3.0, 16.4-x); d = cut(d, s, .7)
        d = cut(d, np.maximum(np.abs(z-zc-9)-1.0, np.maximum(-y-6, 4-np.minimum(19-y*-1, 99))*0+(-17.6-y)*-1), .4)
    d = np.minimum(d, rail(P, -160, -272, 38.5)); return d
def mg_barrel(P):
    d = rod(P, 'z', (0, 26, 0), 8.0, -318, -150, .6); m = rod(P, 'z', (0, 26, 0), 12.0, -322, -284, 1.6)
    a = np.arctan2(P[:, 1]-26, P[:, 0])/(2*np.pi)*6; rr = np.hypot(P[:, 0], P[:, 1]-26)
    m = cut(m, np.maximum(np.abs((a+.5) % 1-.5)*rr*1.05-2.1, np.maximum(np.abs(P[:, 2]+304)-11, 6.5-rr)), .6); d = np.minimum(d, m)
    return cut(d, rod(P, 'z', (0, 26, 0), 5.2, -400, -270, .1), 1.2)
def mg_mag(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; c = np.hypot(z+119+260, y+20)-260                 # a gentle curve forward
    d = cmax(cmax(x-10.8, np.abs(c)-19.5, 2.2), np.maximum(y+2, -134-y), 1.0)
    for o in (-10, 0, 10): d = cut(d, np.maximum(np.abs(c-o)-1.6, np.maximum(9.9-x, np.maximum(y+38, -124-y))), .5)
    return cut(d, cbox(P, (-7.6, -10, -136), (7.6, 9, -104), .5), .3)
def mg(P): return np.minimum.reduce([mg_lower(P), mg_upper(P), mg_fore(P), mg_barrel(P), mg_mag(P), mg_sights(P)])
# ---- shotgun
def sg_body(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    d = cmax(poly(z, y, [(32, 13), (32, 42), (22, 52), (-146, 52), (-152, 46), (-152, -2), (-146, -6), (-92, -5), (-30, -5), (10, -3), (26, 5)]), x-14.4, 2.6)
    d = smin(d, grip(P), 6); g, h = guard(P); d = np.maximum(smin(d, g, 3), -h)
    d = cut(d, cbox(P, (7, 27, -132), (30, 45, -66), 2.0), .8); d = cut(d, cbox(P, (-9.6, -20, -148), (9.6, 1, -96), 2.0), 1.2)
    d = cut(d, np.maximum(np.abs(y-20.5)-.6, np.maximum(13.4-x, np.abs(z+60)-86)), .2)
    d = cut(d, np.maximum(rod(P, 'z', (0, 29, 0), 9.5, 29.8, 40, .2), -rod(P, 'z', (0, 29, 0), 6.0, 20, 40, .2)), .4)
    d = np.minimum(d, rail(P, 14, -140, 52)); return pins(P, d, ((8, 18, 2.6), (8, -88, 2.8), (3, -40, 2.2), (44, 10, 2.0), (30, -145, 2.4)), 12)
def sg_steel(P):
    d = rod(P, 'z', (0, 38, 0), 11.6, -352, -140, 1.0); d = np.minimum(d, rod(P, 'z', (0, 14, 0), 12.4, -318, -140, 1.0)); d = np.minimum(d, rod(P, 'z', (0, 14, 0), 14.0, -334, -312, 2.2))
    k = np.arctan2(P[:, 1]-14, P[:, 0])/(2*np.pi)*18; d = cut(d, np.maximum(np.abs((k+.5) % 1-.5)-.2, np.maximum(13.2-np.hypot(P[:, 0], P[:, 1]-14), np.abs(P[:, 2]+323)-7)), .3)
    c = cmax(poly(np.abs(P[:, 0]), P[:, 1], [(-5, 8), (9, 6), (15.6, 12), (14.6, 26), (14.6, 38), (9, 50), (-5, 52)]), np.abs(P[:, 2]+300)-6, 1.0); d = np.minimum(d, c)
    d = cut(d, rod(P, 'x', (0, 26, -300), 3.0, 13.6, 20, .1), .3); return cut(d, rod(P, 'z', (0, 38, 0), 9.2, -400, -200, .1), .9)
def sg_shield(P):   # a pierced cover over the barrel
    x, y, z = np.abs(P[:, 0]), P[:, 1]-38, P[:, 2]; rr = np.hypot(P[:, 0], y); d = cmax(np.abs(rr-16.4)-1.2, np.maximum(np.maximum(z+158, -290-z), -y-3), .5)
    a = np.arctan2(P[:, 0], y); 
    for zc in range(-280, -165, 14):
        for ac in (-1.05, 0, 1.05): d = cut(d, np.maximum(np.hypot(np.maximum(np.abs(z-zc)-2.2, 0), (a-ac)*16.4)-3.0, 10-rr), .4)
    return np.minimum(d, cmax(poly(z, y, [(-280, 15), (-281, 24), (-284, 24), (-288, 15)]), x-1.8, .4))
def sg_dot(P): return rod(P, 'z', (0, 60.4, 0), 1.2, -281.5, -280.4, .2)
def sg_pump(P):
    x, y, z = np.abs(P[:, 0]), P[:, 1]-14, P[:, 2]; g = np.abs(((z+205)/9+.5) % 1-.5)*9-2.2
    d = cmax(cmax(x-19.2, y-10.5, 5), -y-19.2, 9.5); d = cmax(d, np.maximum(z+158, -252-z), 2.4); d = cut(d, np.maximum(g, np.maximum(-d-1.7, np.abs(z+205)-38)), .7)
    return cut(d, rod(P, 'z', (0, 14, 0), 12.9, -400, 0, .1), .5)
def sg_bolt(P): return cbox(P, (3, 28.5, -130), (12.6, 43.5, -68), 1.2)
def sg_saddle(P):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]; d = cbox(P, (-17.4, 23.5, -142), (-13.6, 49.5, -52), .8)
    for i in range(4):
        zc = -64-i*22.5; r = np.hypot(x+28.4, z-zc); d = np.minimum(d, cmax(np.maximum(np.abs(r-11.6)-1.0, -(x+28.4+7)*1.0-3), np.abs(y-35)-5.5, .5))
    return d
def saddle_shells(P, brass):
    d = None
    for i in range(4):
        zc = -64-i*22.5; c = (-28.4, 0, zc); a = np.minimum(rod(P, 'y', c, 10.5, 15.5, 26, .6), rod(P, 'y', c, 11.2, 13.5, 16, .4)) if brass else rod(P, 'y', c, 10.2, 25, 62, 1.6)
        d = a if d is None else np.minimum(d, a)
    return d
def sg_shells(P): return saddle_shells(P, False)
def sg_heads(P): return cut(saddle_shells(P, True), np.minimum.reduce([rod(P, 'y', (-28.4, 0, -64-i*22.5), 3.2, 0, 14.4, .1) for i in range(4)]), .3)
def sg(P): return np.minimum.reduce([sg_body(P), sg_steel(P), sg_shield(P), sg_pump(P), sg_saddle(P), sg_shells(P), sg_heads(P)])
# ---- what flies out, lying along z, centred
def case_(P): return cut(np.minimum(cmax(np.hypot(P[:, 0], P[:, 1])-4.9, np.abs(P[:, 2])-9.6, .4), rod(P, 'z', (0, 0, 0), 5.0, 8.2, 9.8, .3)), np.minimum(rod(P, 'z', (0, 0, 0), 4.4, -20, 6, .1), np.maximum(np.abs(P[:, 2]-7.6)-.5, 4.3-np.hypot(P[:, 0], P[:, 1]))), .15)
def hull(P): return cut(rod(P, 'z', (0, 0, 0), 10.2, -27, 14, .8), rod(P, 'z', (0, 0, 0), 8.2, -40, 10, .1), .5)
def head(P): return np.minimum(rod(P, 'z', (0, 0, 0), 10.5, 13, 25, .5), rod(P, 'z', (0, 0, 0), 11.3, 24, 26.5, .4))
if __name__ == '__main__':
    only = sys.argv[1:]
    for name, f, lo, hi, w, vox, tris in (
        ('mg_lower', mg_lower, (-20, -122, -154), (20, 18, 48), mg, .7, 22000), ('mg_upper', mg_upper, (-18, 12, -160), (18, 57, 35), mg, .55, 26000), ('mg_sights', mg_sights, (-13, 50, -147), (13, 67, 19), mg, .5, 4000),
        ('mg_dots', mg_dots, (-10, 58, -138), (10, 65, 16), mg, .3, 900), ('mg_bolt', mg_bolt, (-37, 26, -58), (3, 41, -30), mg, .5, 3000), ('mg_port', mg_port, (2, 24, -130), (16, 41, -70), mg, .7, 500), ('mg_fore', mg_fore, (-22, -2, -280), (22, 48, -152), mg, .6, 24000),
        ('mg_barrel', mg_barrel, (-15, 11, -326), (15, 41, -146), mg, .6, 7000), ('mg_mag', mg_mag, (-14, -138, -190), (14, 2, -90), mg_mag, .7, 6000),
        ('sg_body', sg_body, (-19, -122, -156), (19, 62, 48), sg, .7, 26000), ('sg_steel', sg_steel, (-19, -4, -358), (19, 56, -136), sg, .7, 14000), ('sg_shield', sg_shield, (-20, 32, -294), (20, 66, -154), sg, .5, 18000), ('sg_dot', sg_dot, (-3, 57, -284), (3, 64, -278), sg, .3, 300),
        ('sg_pump', sg_pump, (-23, -9, -256), (23, 28, -154), sg, .6, 16000), ('sg_bolt', sg_bolt, (0, 26, -134), (16, 47, -64), sg, .7, 600), ('sg_saddle', sg_saddle, (-43, 20, -146), (-11, 53, -48), sg, .6, 9000), ('sg_shells', sg_shells, (-42, 22, -146), (-15, 65, -50), sg, .7, 4000), ('sg_heads', sg_heads, (-42, 11, -146), (-15, 28, -50), sg, .6, 4000),
        ('case', case_, (-7, -7, -12), (7, 7, 12), case_, .35, 900), ('hull', hull, (-13, -13, -30), (13, 13, 17), hull, .5, 2400), ('head', head, (-14, -14, 10), (14, 14, 29), head, .6, 800)):
        if only and not any(o in name for o in only): continue
        make(name, f, lo, hi, w, vox, tris)
