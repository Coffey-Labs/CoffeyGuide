# Shaman (Enhancement): the stones become carved redwood totems; axes, wind and lightning round a totem's face.
from kit import *
TOTEM = [(0, '#0c0402'), (.24, '#33130a'), (.46, '#652a16'), (.64, '#954c2b'), (.82, '#cb8455'), (1, '#f7d2aa')]
COPPER = [(0, '#130702'), (.24, '#4c2408'), (.46, '#94541a'), (.64, '#cf8c3c'), (.82, '#f5c87c'), (1, '#fff4d8')]
STEEL = [(0, '#050a0d'), (.24, '#1e2f38'), (.46, '#48636f'), (.64, '#7f9ca6'), (.82, '#c0dbe0'), (1, '#ffffff')]
CY = [(0, '#032a38'), (.25, '#08647e'), (.45, '#1cb4d0'), (.62, '#70ecf8'), (.8, '#ccfcff'), (1, '#ffffff')]
BONE = [(0, '#1e1208'), (.24, '#604a2e'), (.46, '#a0845c'), (.64, '#d0b98e'), (.82, '#f2e5c6'), (1, '#ffffff')]; G = '#58e4f8'; BOLT = '#3fd0f0'
P_ = lambda w, h, s: piece(w, h, s, '#3ac8e0', (1.0, .96, .86)); S_ = variant('shaman', STONE=TOTEM, COPPER=COPPER, STORM=CY, G=G, BOLT=BOLT)
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); ax = 'xy' if corner else ('y' if vertical else 'x'); p.metal(f(rect(x0, A, x1, B)), TOTEM, bevel=7, depth=.9, grain=.08, wear=.9, spec=.2, gloss=16, streak=(46, 3, 2.0, .5, ax)); lips(p, f, x0, x1, COPPER, w=5.5, spec=.5)
    sp = []
    for c in range(-128, 768, 128):
        if x0 < c - 14 < x1 and not (corner and c < 200): p.metal(f(poly([(c - 13, A - 5), (c + 13, A - 5), (c + 9, M), (c + 13, B + 5), (c - 13, B + 5), (c - 9, M)])), COPPER, bevel=5, grain=.08, wear=1, spec=.55); p.metal(f(poly([(c - 5, M - 6), (c + 5, M - 6), (c + 5, M + 6), (c - 5, M + 6)])), TOTEM, bevel=3, grain=.05, spec=.3)
        if x0 < c + 40 and c + 88 < x1 and not (corner and c + 64 < 200): sp += [((c // 128 * 3 + i) % 8, c + 44 + i*20, M) for i in range(3)]
    S_.glyphs(p, sp + [(i, M, x) for i, x, _ in sp] if corner else ([(i, M, x) for i, x, _ in sp] if vertical else sp), .85)
def totem(p, c, k):
    """A carved spirit face: heavy brow, lit eyes, tusks."""
    T = lambda d: f'<g transform="translate({c[0]} {c[1]}) scale({k})"><path d="{d}"/></g><g transform="translate({c[0]} {c[1]}) scale({-k} {k})"><path d="{d}"/></g>'; w = dict(grain=.10, graincell=9, wear=1, spec=.25, streak=(5, 26, 1.4, .4, 'x'))
    p.metal(T('M-.5 -60 L24 -60 L30 -50 L50 -46 L54 -20 L48 18 L40 44 L22 58 L-.5 62Z'), TOTEM, bevel=12*k, depth=.8, **w); p.metal(T('M-.5 -56 L14 -52 L9 -28 L-.5 -24Z'), COPPER, bevel=5*k, grain=.06, wear=1, spec=.5, sh=SOFT)
    eye = T('M10 -12 L42 -22 L40 -2 L16 4Z'); p.over(rgb('#05090a'), p.mask(eye)); glowshape(p, T('M15 -9 L38 -17 L36 -4 L18 1Z'), CY, G, bloom=8*k, hot=2.0, k=1)
    p.metal(T('M-.5 -22 L10 -24 L46 -38 L50 -24 L14 -10 L-.5 -8Z'), COPPER, bevel=5*k, grain=.08, wear=1, spec=.5, sh=dict(amt=.7, soft=2, dx=.6, dy=2.5)); p.metal(T('M-.5 -12 L6 -10 L13 16 L8 22 L-.5 24Z'), TOTEM, bevel=6*k, profile='ridge', grain=.06, wear=1, spec=.3, sh=SOFT, tint=lambda s, col, L, d: ramp(L + .10, TOTEM))
    p.over(rgb('#0a0403'), p.mask(T('M-.5 32 L26 28 L30 36 L22 48 L-.5 50Z'))); p.metal(T('M2 31 L9 31 L6 41Z') + T('M12 30 L18 29 L16 39Z') + T('M4 50 L11 49 L8 41Z'), BONE, bevel=3*k, grain=.03, spec=.5, outline=.9)
    for s in (1, -1): horn(p, coil(c[0] + s*26*k, c[1] + 42*k, 90 - s*80, 40*k, -s*1.2, -s*1.9, 1, 30), 7*k, BONE, 5)
    for y, x in ((10, 30), (18, 27)): p.metal(T(f'M{x} {y} L{x+17} {y-4} L{x+16} {y} L{x} {y+4}Z'), COPPER, bevel=2*k, grain=.03, spec=.4, outline=.9, sh=SOFT)
def staxe(p, x, y, a, L, k, side):
    q = at(x, y, a); p.metal(poly([q(0, -4.5), q(L + 18, -3.8), q(L + 18, 3.8), q(0, 4.5)]), TOTEM, bevel=4.5, grain=.1, spec=.25); axe(p, *q(L), a + side*90, k, STEEL); p.metal(poly([q(L - 17, -8), q(L + 17, -8), q(L + 17, 8), q(L - 17, 8)]), COPPER, bevel=4, grain=.07, wear=1, spec=.55); blade(p, *q(L + 15), a, 24, 6, STEEL, fuller=False); blade(p, *q(L), a - side*90, 28, 7, STEEL, fuller=False)
BR = lambda e: [(88, A-6-e), (132, A-6-e), (132, A-2-e), (148, A-2-e), (148, M-10-e*.8), (172+e*1.5, M), (148, M+10+e*.8), (148, B+2+e), (132, B+2+e), (132, B+6+e), (88, B+6+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88); J = []
    for x0, y0, x1, y1, n, am, sd, w in ((96, 70, 128, 6, 7, 8, 6, .95), (134, 72, 196, 24, 7, 8, 9, .9), (176, 74, 240, 46, 6, 6, 12, .7)): J += [(jag(x0, y0, x1, y1, n, am, sd), w), (jag(y0, x0, y1, x1, n, am, sd + 40), w)]
    bolts(p, J, 5.4, BOLT, bloom=9)
    for s in (1, -1): axe(p, *at(*c, -135)(6), -135 + s*40, .90, STEEL)
    p.metal(poly([at(*c, -135)(u, v) for u, v in ((20, -11), (92, -11), (100, -6), (116, 0), (100, 6), (92, 11), (20, 11))]), TOTEM, bevel=8, grain=.08, wear=1, spec=.25, streak=(20, 3, 1.5, .4, 'xy')); q = at(*c, -135)
    for u in (62, 84): p.metal(poly([q(u, -13), q(u + 7, -13), q(u + 7, 13), q(u, 13)]), COPPER, bevel=3.4, grain=.06, spec=.6)
    rails(p, 70, 330, corner=True); brace(p, BR, COPPER, TOTEM); S_.glyphs(p, [(4, 140, M), (4, M, 140)], .8); round_boss(p, c, 38, COPPER, TOTEM, COPPER); S_.orb(p, c, 18.5); return p.finish()
def top():
    W, H = 512, 256; c = (256, 118); p = P_(W, H, 31); Y = 176; J = []
    for s in (1, -1):
        for x0, y0, x1, y1, n, am, sd, w in ((96, 170, 186, 92, 8, 10, 15, .9), (40, 80, 66, 6, 6, 9, 3, 1.0), (130, 120, 176, 50, 6, 7, 19, .7)): J.append((jag(256 + s*x0, y0, 256 + s*x1, y1, n, am, sd + (s > 0)*50), w))
    bolts(p, J, 6, BOLT, bloom=10)
    for s in (-1, 1): staxe(p, 256 - s*26, 196, -90 + s*42, 152, 1.0, s)
    saddle(p, W, S_.SEAT(W, Y, 452), COPPER, TOTEM); S_.glyphs(p, [(i, 256 + s*d, Y) for i, d in ((0, 102), (2, 134)) for s in (1, -1)], .95); totem(p, c, 1.12); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46; bolts(p, [(jag(160 + s*a, y + 8, 160 + s*b, e, 6, 7, sd + (s > 0)*9), w) for s in (1, -1) for a, b, e, sd, w in ((40, 78, 112, 3, .9),)], 4.6, BOLT, bloom=7)
    for s in (1, -1): axe(p, 160 + s*4, y - 2, 90 - s*38, .78, STEEL)
    saddle(p, W, S_.SEAT(W, y, 276, 17), COPPER, TOTEM); S_.glyphs(p, [(5, 218, y), (5, 102, y)], .85); round_boss(p, (160, y), 31, COPPER, TOTEM, COPPER); S_.orb(p, (160, y), 15.5); return p.finish()
edge_h, edge_v = edges(rails, '#3ac8e0')
