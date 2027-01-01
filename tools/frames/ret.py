# Paladin (Retribution): crimson enamel in war-worn gold, hammer heads on the corners, a winged greatsword above.
from kit import *
GOLD = [(0, '#160602'), (.24, '#4d2208'), (.46, '#935618'), (.64, '#cb8d33'), (.82, '#f3ca71'), (1, '#fff6d2')]
PALE = [(0, '#2a1606'), (.24, '#7a5526'), (.46, '#bf9650'), (.64, '#e6c986'), (.82, '#fbedc4'), (1, '#ffffff')]
CRIM = [(0, '#120103'), (.26, '#430509'), (.48, '#7d0f14'), (.66, '#b3221f'), (.84, '#e5604a'), (1, '#ffcfba')]
STEEL = [(0, '#08080b'), (.24, '#2e3036'), (.46, '#686c75'), (.64, '#a3a8b0'), (.82, '#dfe3e7'), (1, '#ffffff')]
SUN = [(0, '#4a1002'), (.25, '#b03a06'), (.45, '#f0851a'), (.62, '#ffc24a'), (.8, '#ffeea6'), (1, '#ffffff')]
P_ = lambda w, h, s: piece(w, h, s, '#ff9a3a', (.84, .96, 1.0)); G = '#ffa030'
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), CRIM, bevel=7, depth=.8, grain=.06, graincell=18, wear=.5, spec=.55, gloss=26); p.recess(f(rect(x0, A + 7, x1, B - 7)), .35, 2)
    if not corner:
        for x in range(-64, 720, 128):
            if x0 < x < x1: p.metal(f(nova((x, M), 8, 4.5, 17, 0, .5)), GOLD, bevel=4, profile='ridge', grain=.04, spec=.5, outline=1); p.metal(f(circ((x, M), 3.2)), PALE, bevel=3, grain=.02, spec=.8, outline=.8)
        for x in range(0, 720, 128):
            if x0 < x < x1: p.metal(f(rect(x - 9, A - 4, x - 4, B + 4) + rect(x + 4, A - 4, x + 9, B + 4)), GOLD, bevel=2.5, grain=.05, wear=.9, spec=.5)
    lips(p, f, x0, x1, GOLD, spec=.45)
def plume(p, x, y, a, L, w, stops, bend=-.5):
    """A feather beaten out of metal, with a raised quill."""
    sp = coil(x, y, a, L, bend*.3, bend*1.6, 1, 34); p.metal(poly(limb(sp, lambda t: w * (min(1, t*3.2 + .35)) * (1 - t**3.2)**.8 + .2)), stops, bevel=w*1.05, profile='ridge', depth=.95, grain=.05, wear=.9, spec=.4, outline=1.3, bounce=.2); p.recess(poly(limb(sp[3:28], lambda t: .8*(1 - t) + .25)), .55, .6)
def hammer(p, c, a):
    q = at(*c, a); p.metal(poly([q(16, -5), q(60, -5), q(60, 5), q(16, 5)]), STEEL, bevel=5, grain=.06, spec=.5)
    o = lambda e: [(48 - e, -27 - e), (55 - e*.5, -35 - e), (80 + e*.5, -35 - e), (88 + e, -26 - e), (84 + e, 0), (88 + e, 26 + e), (80 + e*.5, 35 + e), (55 - e*.5, 35 + e), (48 - e, 27 + e), (52 - e, 0)]
    p.metal(poly([q(*v) for v in o(0)]), GOLD, bevel=7, grain=.06, wear=1, spec=.5); p.metal(poly([q(u, v*.78) for u, v in o(-7.5)]), CRIM, bevel=5, depth=.7, grain=.06, wear=.6, spec=.5, sh=SOFT)
    for s in (1, -1): p.metal(poly([q(49, s*24), q(87, s*23), q(82, s*38), q(54, s*38)]), STEEL, bevel=6, grain=.07, wear=1, spec=.6)
    p.metal(star(q(68), 8, 3, 15, .34, math.radians(a), .6), PALE, bevel=5, profile='ridge', grain=.04, spec=.5)
BR = lambda e: [(88, A-5-e), (128, A-5-e), (144, A-9-e), (147, M-7-e*.5), (173+e*1.5, M), (147, M+7+e*.5), (144, B+9+e), (128, B+5+e), (88, B+5+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for i, (x, L, a) in enumerate(((206, 42, -14), (184, 56, -18), (161, 68, -24), (138, 78, -31), (116, 84, -40))): plume(p, x - 12, A + 3, a, L, 9.5, GOLD if i % 2 else PALE, -.5); plume(p, A + 3, x - 12, 90 - a, L, 9.5, GOLD if i % 2 else PALE, .5)
    p.metal(star(c, 2, 20, 92, .16, math.radians(-108), 1) + star(c, 2, 20, 92, .16, math.radians(-162), 1), GOLD, bevel=6, profile='ridge', grain=.05, spec=.5) if 0 else None
    hammer(p, c, -135); rails(p, 70, 330, corner=True); brace(p, BR, GOLD, CRIM); p.gem(ngon((139, M), 7, 4), SUN, glow=G, seed=3); p.gem(ngon((M, 139), 7, 4), SUN, glow=G, seed=3)
    round_boss(p, c, 37, GOLD, CRIM, GOLD); p.gem(ngon(c, 17, 10, .3), SUN, glow=G, seed=5); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-15-e), (x-98, y-14-e), (x-78, y-20-e), (x-68, y-10-e), (x-42, y-8-e), (x+e*1.7, y), (x-42, y+8+e), (x-68, y+10+e), (x-78, y+20+e), (x-98, y+14+e), (W/2, y+d+e)])
def wing(p, x, y, s, k=1.0):
    A_ = lambda a: a if s > 0 else 180 - a
    for n, (L0, L1, a0, a1, w, st) in enumerate(((176, 104, 4, -66, 12, GOLD), (118, 74, 0, -60, 10.5, PALE), (70, 46, -4, -54, 9, GOLD))):
        N = (7, 6, 5)[n]
        for i in range(N): t = i/(N - 1); plume(p, x + s*6*t*k, y - 10*t*k, A_(a0 + (a1 - a0)*t), (L0 + (L1 - L0)*t)*k, w*k, st, -.55*s)
def top():
    W, H = 512, 256; c = (256, 150); p = P_(W, H, 31); Y = 176
    p.metal(star((256, 118), 20, 30, 112, .11, math.pi/2, .7), PALE, bevel=6, profile='ridge', depth=1.2, grain=.05, wear=.9, spec=.45)
    for s in (1, -1): wing(p, 256 + s*22, 146, s)
    saddle(p, W, SEAT(W, Y, 452), GOLD, CRIM)
    for s in (1, -1):
        for d in (96, 136): p.gem(ngon((256 + s*d, Y), 7, 4), SUN, glow=G, seed=d)
    m = blade(p, 256, 142, -90, 141, 20, STEEL); p.emit(p.mask(poly([(253.2, 128), (254.2, 46), (256, 32), (257.8, 46), (258.8, 128)])), '#ffdf90', .95, bloom=7)
    p.metal(poly([(250, 150), (262, 150), (261, 206), (251, 206)]), CRIM, bevel=5, grain=.12, graincell=4, spec=.35); p.metal(''.join(rect(249, y, 263, y + 3) for y in (182, 190, 198)), GOLD, bevel=1.5, grain=.02, outline=.7); p.metal(circ((256, 212), 9), GOLD, bevel=8, grain=.05, wear=.9, spec=.7)
    p.metal(sym(f'<path d="M256 134 L272 138 C292 142 304 136 312 122 C316 138 306 160 284 160 C272 160 266 164 256 168Z"/>', W), GOLD, bevel=7, grain=.05, wear=.9, spec=.55); p.metal(poly(ngon((256, 150), 17, 8, .39)), GOLD, bevel=4, grain=.05, spec=.7); p.gem(ngon((256, 150), 12.5, 8, .39), SUN, glow=G, seed=7); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1):
        for i, (a, L) in enumerate(((22, 74), (38, 68), (54, 58))): plume(p, 160 + s*16, y + 2, a if s > 0 else 180 - a, L, 8.5, PALE if i % 2 else GOLD, .5*s)
    blade(p, 160, y, 90, 79, 10.5, STEEL); saddle(p, W, SEAT(W, y, 276, 17), GOLD, CRIM)
    for q in (216, 104): p.gem(ngon((q, y), 7, 4), SUN, glow=G, seed=q)
    round_boss(p, (160, y), 31, GOLD, CRIM, GOLD); p.gem(ngon((160, y), 14.5, 10, .3), SUN, glow=G, seed=8); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, bounce='#ff9a3a')
def edge_v(): return edge_piece(rails, True, seed=72, bounce='#ff9a3a')
