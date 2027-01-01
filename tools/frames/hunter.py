# Hunter (Marksmanship): carved yew bound in sinew and bronze, fletching on the rails, a drawn bow on top.
from kit import *
WOOD = [(0, '#120702'), (.24, '#3b1e09'), (.46, '#6c3f17'), (.64, '#9c682e'), (.82, '#cf9f5d'), (1, '#f8dfb0')]
BRONZE = [(0, '#110903'), (.24, '#3f2709'), (.46, '#7a541d'), (.64, '#b18739'), (.82, '#e5c477'), (1, '#fff5d0')]
SINEW = [(0, '#1c1209'), (.26, '#5a4427'), (.5, '#9b7f52'), (.7, '#cdb486'), (.88, '#f0e0bb'), (1, '#ffffff')]
STEEL = [(0, '#080a0b'), (.24, '#2c3336'), (.46, '#616b70'), (.64, '#98a4a8'), (.82, '#d7dfe0'), (1, '#ffffff')]
CREAM = [(0, '#2a1f14'), (.26, '#75604a'), (.48, '#b6a283'), (.66, '#e2d5b8'), (.84, '#f9f3e2'), (1, '#ffffff')]
DUSK = [(0, '#0c0704'), (.3, '#2c1c10'), (.55, '#573b22'), (.78, '#8a6540'), (1, '#d0a878')]
MOSS = [(0, '#0a1804'), (.26, '#2a4d10'), (.48, '#578a22'), (.66, '#92c446'), (.84, '#cdee8e'), (1, '#fbffe4')]
EMER = [(0, '#051a06'), (.25, '#14521a'), (.45, '#35a02c'), (.62, '#85dd4e'), (.8, '#d2ff9e'), (1, '#ffffff')]
P_ = lambda w, h, s: piece(w, h, s, '#b8d060', (.90, .96, 1.0)); G = '#9ae84a'; BAND = [(.58, .72, MOSS), (.80, 1.2, DUSK)]
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); ax = 'xy' if corner else ('y' if vertical else 'x')
    p.metal(f(rect(x0, A, x1, B)), WOOD, bevel=12, depth=.8, grain=.06, wear=.7, spec=.35, gloss=18, streak=(60, 3.2, 2.2, .55, ax)); lips(p, f, x0, x1, BRONZE, w=6, spec=.45)
    if not corner:
        for c in (128, 384, 640, -128):
            if x0 < c < x1:
                p.metal(f(''.join(rect(c + o - 3.2, A - 4, c + o + 3.2, B + 4) for o in (-21, -14, -7, 7, 14, 21))), SINEW, bevel=3.2, grain=.12, graincell=3, wear=.9, spec=.25, outline=1.2); p.metal(f(poly([(c - 9, A - 5), (c - 3, A - 5), (c + 9, B + 5), (c + 3, B + 5)]) + poly([(c + 9, A - 5), (c + 3, A - 5), (c - 9, B + 5), (c - 3, B + 5)])), SINEW, bevel=3, grain=.12, graincell=3, wear=.9, spec=.25, outline=1.2)
def arrow(p, x, y, a, L, w, shaft=True):
    """A broadhead on a shaft, its head ending at L."""
    q = at(x, y, a)
    if shaft: p.metal(poly([q(0, -2.6), q(L - w*1.6, -2.2), q(L - w*1.6, 2.2), q(0, 2.6)]), WOOD, bevel=2.6, grain=.05, spec=.3, outline=1);
    p.metal(poly([q(L, 0), q(L - w*1.3, w*.62), q(L - w*2.5, w), q(L - w*1.95, w*.28), q(L - w*1.95, -w*.28), q(L - w*2.5, -w), q(L - w*1.3, -w*.62)]), STEEL, bevel=w*.62, profile='ridge', depth=1.15, grain=.07, wear=1, spec=.6); p.metal(''.join(poly([q(L - w*o, -3.6), q(L - w*o + 3, -3.6), q(L - w*o + 3, 3.6), q(L - w*o, 3.6)]) for o in (2.15, 2.5)), SINEW, bevel=1.6, grain=.03, outline=.8)
BR = lambda e: [(88, A-5-e), (130, A-5-e), (143, A-1-e), (158, M-4-e*.6), (172+e*1.5, M), (158, M+4+e*.6), (143, B+1+e), (130, B+5+e), (88, B+5+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for i, (x, L, a) in enumerate(((222, 34, -24), (200, 46, -29), (177, 56, -35), (153, 64, -42), (129, 70, -50))):
        feather(p, x - 14, A + 5, a, L, 9.5, CREAM, BAND, i); feather(p, A + 5, x - 14, 90 - a, L, 9.5, CREAM, BAND, i + 9)
    for a, L in ((-110, 88), (-160, 88), (-135, 116)): arrow(p, *c, a, L, 13 if L > 100 else 10)
    rails(p, 70, 330, corner=True); brace(p, BR, BRONZE, WOOD, ki=dict(streak=(40, 3, 1.5, .45, 'xy'))); p.gem(ngon((140, M), 6.5, 6), EMER, glow=G, seed=3); p.gem(ngon((M, 140), 6.5, 6), EMER, glow=G, seed=3)
    round_boss(p, c, 37, BRONZE, WOOD, BRONZE, kf=dict(streak=(30, 3, 1.2, .4, 'x'))); p.gem(ngon(c, 17, 8, .39), EMER, glow=G, seed=5); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-14-e), (x-112, y-13-e), (x-80, y-9-e), (x-58, y-12-e), (x-34, y-5-e), (x+e*1.7, y), (x-34, y+5+e), (x-58, y+12+e), (x-80, y+9+e), (x-112, y+15+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; c = (256, 158); p = P_(W, H, 31); Y = 178
    for i, (a, L) in enumerate(((80, 176), (68, 158), (56, 140), (44, 122))):
        for s in (1, -1): feather(p, c[0] + s*14, c[1] + 2, -90 + s*a, L, 13, CREAM, BAND, i*2 + (s > 0))
    tip = (404, 116); st = f'<path d="M{tip[0]} {tip[1]} L256 168 L{W-tip[0]} {tip[1]}" fill="none" stroke="#fff" stroke-width="2.1"/>'; p.metal(st, SINEW, bevel=1.2, grain=.02, outline=.5)
    bow = chain(((256, 74), (292, 70), (318, 82), (344, 104)), ((344, 104), (366, 123), (386, 134), (404, 116)), ((404, 116), (411, 108), (410, 98), (404, 93)))
    for s in (0, 1): g = poly(limb(bow, lambda t: 8.5 - 4.6*t + 2.4*math.sin(math.pi*min(1, t*1.25)))); p.metal(mirror(g, W) if s else g, WOOD, bevel=8, grain=.06, wear=.8, spec=.5, gloss=20, streak=(50, 3, 1.5, .4, 'x'))
    for x, y, a in ((300, 76, 16), (344, 104, 42), (386, 129, -8)):
        g = rot(rect(x - 7, y - 11, x + 7, y + 11), a, (x, y)); p.metal(sym(g, W), BRONZE, bevel=4, grain=.07, wear=.9, spec=.6)
    arrow(p, 256, 172, -90, 168, 17); p.metal(''.join(rect(236, y, 276, y + 5.4) for y in (62, 68, 74, 80, 86)), SINEW, bevel=2.7, grain=.08, graincell=3, outline=1.1)
    saddle(p, W, SEAT(W, Y, 452), BRONZE, WOOD, ki=dict(streak=(50, 3, 1.6, .45, 'x')))
    for s in (1, -1):
        for d in (92, 138): p.gem(ngon((c[0] + s*d, Y), 7, 6), EMER, glow=G, seed=d)
    round_boss(p, (256, 166), 39, BRONZE, WOOD, BRONZE, kf=dict(streak=(30, 3, 1.2, .4, 'x'))); p.gem(ngon((256, 166), 18.5, 8, .39), EMER, glow=G, seed=7); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): feather(p, 160 + s*18, y + 6, 90 - s*30, 72, 10, CREAM, BAND, 3 + s); feather(p, 160 + s*30, y + 4, 90 - s*56, 62, 9, CREAM, BAND, 7 + s)
    arrow(p, 160, y, 90, 80, 11.5); saddle(p, W, SEAT(W, y, 276, 17), BRONZE, WOOD, ki=dict(streak=(50, 3, 1.6, .45, 'x')))
    for q in (212, 108): p.gem(ngon((q, y), 7, 6), EMER, glow=G, seed=q)
    round_boss(p, (160, y), 30, BRONZE, WOOD, BRONZE); p.gem(ngon((160, y), 14, 8, .39), EMER, glow=G, seed=8); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, bounce='#b8d060')
def edge_v(): return edge_piece(rails, True, seed=72, bounce='#b8d060')
