# Warrior (Protection): the same plate, doubled and bolted; layered bands at the corners and one great kite shield over a sword.
from kit import *
STEEL = [(0, '#07080a'), (.24, '#282c32'), (.46, '#5a6169'), (.64, '#929aa2'), (.82, '#d2d8dc'), (1, '#ffffff')]
IRON = [(0, '#050505'), (.3, '#17181b'), (.55, '#303238'), (.75, '#555961'), (.92, '#8f959d'), (1, '#dde1e4')]
HIDE = [(0, '#100702'), (.24, '#3a210e'), (.46, '#6d4523'), (.64, '#9b6c3e'), (.82, '#cfa172'), (1, '#f6dcb8')]
BRASS = [(0, '#150902'), (.24, '#4b2d09'), (.46, '#8d6118'), (.64, '#c69534'), (.82, '#f2cf7c'), (1, '#fff7da')]
AMB = [(0, '#3a1a00'), (.25, '#935004'), (.45, '#e09a18'), (.62, '#ffd050'), (.8, '#fff0b0'), (1, '#ffffff')]; G = '#ffc650'
P_ = lambda w, h, s: piece(w, h, s, '#d8943a', (.90, .96, 1.0))
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), IRON, bevel=6, grain=.10, graincell=18, wear=1, spec=.5); p.recess(f(rect(x0, A + 8, x1, B - 8)), .4, 2); lips(p, f, x0, x1, STEEL, w=8.5, spec=.3, grain=.06, wear=1)
    for c in range(-128, 768, 64):
        if x0 < c - 22 and c + 22 < x1 and not (corner and c < 230):
            if (c // 64) % 2: p.metal(f(circ((c, M), 5)), BRASS, bevel=5, grain=.04, spec=.8, outline=1.1)
            else: p.metal(f(poly([(c - 20, A - 5), (c + 20, A - 5), (c + 20, B + 5), (c - 20, B + 5)])), STEEL, bevel=5, grain=.07, graincell=14, wear=1, spec=.45); p.metal(f(rect(c - 4.5, A - 7, c + 4.5, B + 7)), BRASS, bevel=4, grain=.06, wear=1, spec=.5); p.metal(f(''.join(circ((c + u, M + v), 2.9) for u in (-12.5, 12.5) for v in (-10, 10))), IRON, bevel=2.9, grain=.02, spec=.8, outline=1)
def kite(p, c, h, a=0):
    """A studded kite shield h tall from its middle."""
    t = math.radians(a); R_ = lambda pts: [(c[0] + (x*math.cos(t) - y*math.sin(t))*h, c[1] + (x*math.sin(t) + y*math.cos(t))*h) for x, y in pts]
    half = np.array(chain(((0, -.96), (.30, -.96), (.60, -.88), (.70, -.70)), ((.70, -.70), (.80, -.10), (.46, .74), (0, 1.16)))); full = lambda s: R_([(x*s, (y - .02)*s + .02) for x, y in half] + [(-x*s, (y - .02)*s + .02) for x, y in half[::-1][1:-1]])
    p.metal(poly(full(1)), STEEL, bevel=h*.14, grain=.06, graincell=14, wear=1, spec=.55, gloss=32); p.metal(poly(full(.82)), HIDE, bevel=h*.5, depth=.36, grain=.16, graincell=11, wear=.9, spec=.2, gloss=18, sh=SOFT)
    bar = lambda pts: poly(R_(pts)); p.metal(bar([(-.075, -.80), (.075, -.80), (.11, -.10), (.05, .90), (0, .96), (-.05, .90), (-.11, -.10)]) + bar([(-.60, -.28), (-.60, -.14), (0, -.02), (.60, -.14), (.60, -.28), (0, -.18)]), STEEL, bevel=h*.06, grain=.06, wear=1, spec=.5, sh=SOFT)
    rim = half*.91; d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(rim, axis=0), axis=1))]; pts = [np.array([np.interp(u, d, rim[:, 0]), np.interp(u, d, rim[:, 1])]) for u in np.linspace(0, d[-1], 9)]; studs(p, R_([(s*x, y) for x, y in pts for s in (1, -1)]), max(1.5, h*.034), BRASS)
    b = R_([(0, -.12)])[0]; p.metal(circ(b, h*.27), BRASS, bevel=h*.07, grain=.07, wear=1, spec=.55); p.metal(circ(b, h*.19), STEEL, bevel=h*.19, grain=.05, wear=1, spec=.9, gloss=40, sh=SOFT); p.gem(ngon(b, h*.10, 8, .39), AMB, glow=G, seed=4)
BR = lambda e: [(88, A-7-e), (148, A-7-e), (154, M-9-e*.8), (174+e*1.5, M), (154, M+9+e*.8), (148, B+7+e), (88, B+7+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for r, w, e in ((73, 11, 62), (59, 11, 66), (45, 11, 70)):       # bands of plate, each lapped over the last
        p.metal(arc(c, r, -135 - e, -135 + e, w, .72), STEEL, bevel=6, grain=.07, graincell=16, wear=1, spec=.5); p.metal(arc(c, r + w*.62, -135 - e + 2, -135 + e - 2, 2.2, .8), BRASS, bevel=2.2, grain=.03, spec=.6, outline=.9, shadow=False); studs(p, [at(*c, -135 + d*e)(r - 2) for d in (-.86, -.43, 0, .43, .86)], 2.9, IRON)
    for x, h, w in ((210, 12, 14), (184, 19, 15)): g = f'<path d="M{x-w} {A+4} L{x-w} {A-h*.8} L{x-w*.6} {A-h} L{x+w*.6} {A-h} L{x+w} {A-h*.8} L{x+w} {A+4}Z"/>'; p.metal(both(g), STEEL, bevel=6, grain=.06, wear=1, spec=.5); p.metal(both(circ((x, A - h*.45), 2.8)), BRASS, bevel=2.8, grain=.02, spec=.8, outline=.9)
    rails(p, 70, 330, corner=True); brace(p, BR, STEEL, HIDE); p.metal(both(circ((141, M), 5)), BRASS, bevel=5, grain=.05, spec=.8); kite(p, (88, 88), 42, -45); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-16-e), (x-96, y-16-e), (x-92, y-20-e), (x-64, y-20-e), (x-60, y-12-e), (x-34, y-9-e), (x+e*1.7, y), (x-34, y+9+e), (x-60, y+12+e), (x-64, y+20+e), (x-92, y+20+e), (x-96, y+15+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; p = P_(W, H, 31); Y = 178; S = lambda g: sym(g, W)
    for i, (x, h) in enumerate(((150, 32), (126, 54), (101, 76), (74, 98))):       # plates stepping up to the shield
        g = f'<path d="M{256+x-22} {Y} L{256+x-22} {Y-h-8} L{256+x+6} {Y-h-2} L{256+x+22} {Y-h+16} L{256+x+20} {Y}Z"/>'; p.metal(S(g), STEEL, bevel=7, grain=.07, graincell=16, wear=1, spec=.5); p.metal(S(poly([(256+x-22, Y-h-9), (256+x+7, Y-h-3), (256+x+24, Y-h+16), (256+x+19, Y-h+18), (256+x+4, Y-h+4), (256+x-22, Y-h-2)])), BRASS, bevel=3, grain=.05, wear=1, spec=.5, outline=1); p.metal(S(circ((256 + x + 9, Y - h*.62), 3.2)), IRON, bevel=3.2, grain=.02, spec=.8, outline=1)
    for s in (1, -1): blade(p, 256, 120, -90 + s*34, 118, 10, STEEL)
    blade(p, 256, 110, -90, 108, 15, STEEL); saddle(p, W, SEAT(W, Y, 452), STEEL, IRON); studs(p, [(256 + s*d, Y) for s in (1, -1) for d in (110, 124)], 4.6, BRASS); kite(p, (256, 122), 82); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): blade(p, 160, y, 90 - s*42, 74, 9, STEEL)
    saddle(p, W, SEAT(W, y, 276, 17), STEEL, IRON); studs(p, [(218, y), (102, y)], 4.4, BRASS); kite(p, (160, y + 8), 44); return p.finish()
edge_h, edge_v = edges(rails, '#d8943a')
