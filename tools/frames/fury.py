# Warrior (Fury): the same plate hacked black and split by rage; red fire, and twin axes instead of a shield.
from kit import *; from warlock import fel
STEEL = [(0, '#060404'), (.24, '#241d1c'), (.46, '#504442'), (.64, '#857674'), (.82, '#c6bab6'), (1, '#ffffff')]
IRON = [(0, '#050203'), (.3, '#170c0d'), (.55, '#2e1c1c'), (.75, '#503634'), (.92, '#8a6a64'), (1, '#dcc0b8')]
RAW = [(0, '#0c0202'), (.24, '#2c0807'), (.46, '#561410'), (.64, '#82281e'), (.82, '#ba5a44'), (1, '#f0b49c')]
RED = [(0, '#170102'), (.25, '#560608'), (.46, '#8f1013'), (.64, '#c22622'), (.82, '#ee6a55'), (1, '#ffd9c8')]
FD = [(0, '#200104'), (.3, '#62060c'), (.52, '#a80f12'), (.72, '#e02a1a'), (.9, '#ff6e40'), (1, '#ffc49c')]; FH = [(0, '#5c0408'), (.28, '#c01812'), (.5, '#f8452a'), (.7, '#ff8450'), (.88, '#ffcc96'), (1, '#fff6e0')]
HOT = [(0, '#6a0206'), (.4, '#e0200f'), (.72, '#ff7a40'), (1, '#ffe8c4')]; RUBY = [(0, '#300206'), (.25, '#82060c'), (.45, '#d81a14'), (.62, '#ff5a38'), (.8, '#ffb694'), (1, '#ffffff')]; G = '#ff3a1e'
P_ = lambda w, h, s: piece(w, h, s, '#ff4020', (.84, .97, 1.0)); W_ = variant('warrior', STEEL=STEEL, IRON=IRON, LEATHER=RAW, BRASS=STEEL)
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), IRON, bevel=5, grain=.30, graincell=13, wear=1, spec=.4); p.recess(f(rect(x0, A + 7, x1, B - 7)), .6, 2); seam(p, x0, vertical, corner, 411, HOT, .95, 15, 1.1, 3.0, 5); lips(p, f, x0, x1, STEEL, w=7.5, spec=.3, grain=.16, graincell=9, wear=1)
    nick = [(c + o, s) for c in range(-128, 768, 128) for o, s in ((22, 1), (47, -1), (92, 1)) if x0 < c + o < x1 and not (corner and c + o < 190)]; p.rgb *= (1 - p.mask(f(''.join(poly([(x - 4, A - 3 if s > 0 else B + 3), (x + 4, A - 3 if s > 0 else B + 3), (x + 1, A + 5 if s > 0 else B - 5)]) for x, s in nick)))*.8)[..., None]
    if not corner:
        for c in (128, 384, 640, -128):
            if x0 < c < x1: p.metal(f(''.join(poly([(c + o - 7, A - 5), (c + o + 7, A - 5), (c + o + 2, B + 5), (c + o - 12, B + 5)]) for o in (-15, 1, 17))), RAW, bevel=5, grain=.22, graincell=6, wear=.9, spec=.25, outline=1.5)
def heart(p, c, R):
    p.metal(star(c, 8, R*.7, R*1.42, .22, math.pi/8), STEEL, bevel=6, profile='ridge', grain=.08, wear=1, spec=.5); round_boss(p, c, R, STEEL, IRON, STEEL); p.gem(ngon(c, R*.44, 8, .39), RUBY, glow=G, seed=5)
def greataxe(p, x, y, a, L, k, side):
    q = at(x, y, a); p.metal(poly([q(0, -5), q(L + 20, -4), q(L + 20, 4), q(0, 5)]), RAW, bevel=5, grain=.2, graincell=5, wear=.9, spec=.25); h = q(L); axe(p, *h, a + side*90, k, STEEL, RED); axe(p, *h, a - side*90, k*.72, STEEL, RED); p.metal(poly([q(L - 20, -9), q(L + 20, -9), q(L + 20, 9), q(L - 20, 9)]), IRON, bevel=4, grain=.1, wear=1, spec=.5); blade(p, *q(L + 18), a, 26, 7, STEEL, fuller=False)
BR = lambda e: [(88, A-6-e), (130, A-6-e), (148, A-15-e), (142, M-8-e*.4), (174+e*1.5, M), (142, M+8+e*.4), (148, B+15+e), (130, B+6+e), (88, B+6+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88); Y = A + 2
    fel(p, [(112, Y, 62, 26, 13), (138, Y, 50, 27, 12), (164, Y, 37, 24, 10), (188, Y, 25, 20, 8), (208, Y, 14, 15, 6)], FD, A, 66, both, '', 10); fel(p, [(106, Y, 42, 19, 10), (128, Y, 33, 20, 9), (151, Y, 25, 18, 7), (174, Y, 16, 15, 6)], FH, A, 52, both, '', 8)
    for s in (1, -1): axe(p, *at(*c, -135)(4), -135 + s*42, .92, STEEL, RED)
    blade(p, *c, -135, 112, 10, STEEL, RED, .35); rails(p, 70, 330, corner=True); brace(p, BR, STEEL, RAW, ko=dict(grain=.14)); p.gem(ngon((138, M), 6.5, 4), RUBY, glow=G, seed=3); p.gem(ngon((M, 138), 6.5, 4), RUBY, glow=G, seed=3); heart(p, c, 35); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-15-e), (x-102, y-14-e), (x-80, y-24-e), (x-76, y-9-e), (x-52, y-16-e), (x-46, y-6-e), (x+e*1.7, y), (x-46, y+6+e), (x-52, y+16+e), (x-76, y+9+e), (x-80, y+24+e), (x-102, y+14+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; c = (256, 150); p = P_(W, H, 31); Y = 176; S = lambda g: sym(g, W)
    fel(p, [(272, Y, 150, 20, 19), (300, Y, 128, 30, 18), (330, Y, 98, 36, 16), (360, Y, 70, 36, 14), (389, Y, 46, 32, 12), (414, Y, 25, 25, 9)], FD, Y, 140, S, '', 11); fel(p, [(268, Y, 104, 16, 14), (296, Y, 84, 22, 13), (322, Y, 64, 27, 12), (349, Y, 44, 27, 10), (375, Y, 28, 23, 8)], FH, Y, 100, S, '', 9)
    for s in (-1, 1): greataxe(p, c[0] - s*34, c[1] + 46, -90 + s*41, 148, 1.02, s)
    saddle(p, W, SEAT(W, Y, 452), STEEL, IRON, ko=dict(grain=.12));
    for s in (1, -1): p.gem(ngon((256 + s*96, Y), 7, 4), RUBY, glow=G, seed=3)
    heart(p, c, 44); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): axe(p, 160 + s*6, y - 2, 90 - s*40, .80, STEEL, RED)
    blade(p, 160, y, 90, 80, 9, STEEL, RED, .35); saddle(p, W, SEAT(W, y, 276, 17), STEEL, IRON, ko=dict(grain=.12)); heart(p, (160, y), 27); return p.finish()
edge_h, edge_v = edges(rails, '#ff4020')
