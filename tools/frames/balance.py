# Druid (Balance): the roots silvered by moonlight, leaves gone blue, and a crescent moon cradling a star before the sun.
from kit import *
ASH = [(0, '#08080d'), (.24, '#272938'), (.46, '#555a74'), (.64, '#8990ac'), (.82, '#c6cde2'), (1, '#ffffff')]
LEAF = [(0, '#050a1c'), (.24, '#152a5a'), (.46, '#2f549c'), (.64, '#6088d0'), (.82, '#a8c6f6'), (1, '#f4faff')]; FRESH = [(0, '#120a2a'), (.24, '#38246a'), (.46, '#6a4cac'), (.64, '#9c80dc'), (.82, '#d2c0fa'), (1, '#fbf6ff')]
GOLD = [(0, '#1c0e03'), (.24, '#654212'), (.46, '#b08030'), (.64, '#e4ba58'), (.82, '#fdeaa4'), (1, '#ffffff')]; MOON = [(0, '#12141f'), (.24, '#4c5470'), (.46, '#929cba'), (.64, '#c6d0e6'), (.82, '#eef3fc'), (1, '#ffffff')]
SEED = [(0, '#0a1450'), (.25, '#2444a8'), (.45, '#5a84f0'), (.62, '#9cc0ff'), (.8, '#dcebff'), (1, '#ffffff')]; G = '#8cb0ff'
P_ = lambda w, h, s: piece(w, h, s, '#7c98ff', (.96, .94, .90)); D = variant('druid', BARK=ASH, LEAF=LEAF, FRESH=FRESH, RUST=GOLD, BONE=MOON, SEED=SEED, G=G)
def moon(p, c, R, rot, thick=.50, open_=44):
    g = crescent(c, R, rot, open_, thick); m, d = p.metal(g, MOON, bevel=R*.30, grain=.16, graincell=9, wear=1, spec=.45, gloss=24); p.emit(m*.35, G, .55, bloom=R*.16, add=False); rng = np.random.default_rng(int(R)); X, Y = p.grid()
    for _ in range(9):
        a = math.radians(rot + rng.uniform(90, 270)); q = (c[0] + R*.72*math.cos(a), c[1] + R*.72*math.sin(a)); r = R*rng.uniform(.04, .10); e = np.hypot(X - q[0], Y - q[1])/r; p.rgb *= (1 - np.clip(1.2 - e, 0, 1)*m*.32)[..., None]; p.over(np.ones(3, np.float32), np.clip(1 - np.abs(e - 1.15)*4, 0, 1)*m*.25*np.clip((X - q[0] + Y - q[1])/r, 0, 1))
def star8(p, c, R): p.metal(nova(c, 8, R*.30, R*1.0, alt=.58), GOLD, bevel=R*.3, profile='ridge', depth=1.2, grain=.04, wear=.9, spec=.6); glowshape(p, nova(c, 8, R*.16, R*.66, alt=.58), SEED, G, bloom=R*.30, hot=R*.06, k=1)
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for i, (x, a, L) in enumerate(((212, -24, 30), (196, -62, 30), (180, -28, 38), (162, -70, 36), (148, -32, 44), (128, -62, 42))): st = (LEAF, FRESH, LEAF, LEAF, FRESH, LEAF)[i]; leafy(p, x, A + 6, a, L, L*.25, st, .5); leafy(p, A + 6, x, 90 - a, L, L*.25, st, -.5)
    for a, L, st in ((-92, 62, LEAF), (-178, 62, LEAF), (-108, 74, FRESH), (-162, 74, FRESH)): leafy(p, *c, a, L, L*.21, st, .35 if a > -135 else -.35)
    moon(p, at(*c, -135)(48), 47, -135, .44, 40); star8(p, at(*c, -135)(70), 21); D.rails(p, 84, 330, corner=True); p.metal(both(poly(limb(bez([(92, M - 3), (120, A - 3), (146, B + 5), (176, M)], 40), lambda t: 8*(1 - t)**.5 + .6))), ASH, bevel=7, grain=.16, graincell=7, wear=1, spec=.25, streak=(26, 3, 1.8, .4, 'xy'))
    for a, L, st in ((12, 40, LEAF), (-14, 34, FRESH)): leafy(p, 118, M + 4, a, L, L*.25, st, .4); leafy(p, M + 4, 118, 90 - a, L, L*.25, st, -.4)
    D.knot(p, c, 37); return p.finish()
def top():
    W, H = 512, 256; c = (256, 110); p = P_(W, H, 31); Y = 176; S = lambda g: sym(g, W)
    p.metal(star(c, 24, 50, 108, .11, math.pi/2, .76), GOLD, bevel=6, profile='ridge', depth=1.2, grain=.05, wear=.9, spec=.45)
    for i, (x, a, L) in enumerate(((424, -14, 40), (404, -44, 40), (384, -18, 48), (362, -52, 50), (340, -22, 56), (318, -50, 58))):
        for s in (1, -1): leafy(p, 256 + s*(x - 256), Y - 4, a if s > 0 else 180 - a, L, L*.25, (LEAF, FRESH, LEAF, FRESH, LEAF, LEAF)[i], .45*s)
    for ph in (0, math.pi): x = np.arange(0, 197, 4.0); p.metal(S(poly(limb(np.stack([256 + x, Y + 2 + 9*np.sin(x/196*math.pi*4 + ph)*(1 - x/230)], 1), lambda t: 9*(1 - t)**.55 + .6))), ASH, bevel=8, grain=.16, graincell=7, wear=1, spec=.25, streak=(34, 3, 2.2, .42, 'x'), outline=1.8)
    for x, a, L, st in ((330, 24, 34, LEAF), (372, 16, 30, FRESH), (404, 10, 24, LEAF)):
        for s in (1, -1): leafy(p, 256 + s*(x - 256), Y + 8, a if s > 0 else 180 - a, L, L*.25, st, .4*s)
    p.metal(circ(c, 62), ASH, bevel=6, grain=.10, wear=1, spec=.3, tint=lambda s, col, L, d: ramp(L*.40, [(0, '#03040e'), (.6, '#141c48'), (1, '#3c4c92')])); rng = np.random.default_rng(5); p.emit(p.mask(''.join(circ(at(*c, rng.uniform(0, 360))(rng.uniform(8, 54)), rng.uniform(.5, 1.3)) for _ in range(34))), '#e6eeff', .9, bloom=2)
    moon(p, c, 70, -90, .40, 30); star8(p, (256, 98), 40); D.knot(p, (256, 180), 22); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46; S = lambda g: sym(g, W)
    for x, a, L, st in ((232, 24, 30, LEAF), (214, 44, 36, FRESH), (194, 64, 42, LEAF)):
        for s in (1, -1): leafy(p, 160 + s*(x - 160), y, a if s > 0 else 180 - a, L, L*.26, st, .4*s)
    for ph in (0, math.pi): x = np.arange(0, 113, 4.0); p.metal(S(poly(limb(np.stack([160 + x, y + 8*np.sin(x/112*math.pi*2.5 + ph)*(1 - x/130)], 1), lambda t: 8*(1 - t)**.55 + .6))), ASH, bevel=7, grain=.16, graincell=7, wear=1, spec=.25, streak=(34, 3, 2.0, .42, 'x'))
    moon(p, (160, y + 24), 42, 90, .42, 40); D.knot(p, (160, y), 28); star8(p, (160, y + 48), 17); return p.finish()
edge_h, edge_v = edges(D.rails, '#7c98ff')
