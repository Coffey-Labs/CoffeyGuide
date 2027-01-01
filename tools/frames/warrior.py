# Warrior (Arms): hammered plate, notched steel and red leather, with bloodied axe blades at the corners.
from kit import *
STEEL = [(0, '#050608'), (.24, '#1f2329'), (.46, '#474e57'), (.64, '#7a838d'), (.82, '#bcc4cb'), (1, '#ffffff')]
IRON = [(0, '#040405'), (.3, '#131417'), (.55, '#2a2c32'), (.75, '#4b4f57'), (.92, '#838991'), (1, '#d5d9dd')]
LEATHER = [(0, '#0f0503'), (.24, '#2e1209'), (.46, '#542717'), (.64, '#7d4428'), (.82, '#b57b50'), (1, '#ecc79d')]
BRASS = [(0, '#130903'), (.24, '#43260b'), (.46, '#7f5220'), (.64, '#b5843a'), (.82, '#e6c076'), (1, '#fff3cf')]
BLOOD = [(0, '#170102'), (.25, '#560608'), (.46, '#8f1013'), (.64, '#c22622'), (.82, '#ee6a55'), (1, '#ffd9c8')]
P_ = lambda w, h, s: piece(w, h, s, '#d86a3a', (.88, .97, 1.0))
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v))
    p.metal(f(rect(x0, A, x1, B)), IRON, bevel=5, grain=.14, graincell=16, wear=1, spec=.5); p.recess(f(rect(x0, A + 7, x1, B - 7)), .35, 2); lips(p, f, x0, x1, STEEL, w=8, spec=.28, grain=.07, graincell=12, wear=1)
    xs = [x for x in range(-32, 700, 64) if x > x0 and not (corner and x < 190)]; studs(p, [], 3, STEEL) if 0 else p.metal(f(''.join(circ((x, M), 4.2) for x in xs)), STEEL, bevel=4.2, grain=.05, spec=.8, outline=1.1, sh=dict(amt=.7, soft=1.2, dx=.6, dy=1.2))
    if not corner:    # red leather wraps, three turns each
        for c in (128, 384, 640, -128):
            if x0 < c < x1: p.metal(f(''.join(poly([(c + o - 7, A - 5), (c + o + 7, A - 5), (c + o + 2, B + 5), (c + o - 12, B + 5)]) for o in (-15, 1, 17))), LEATHER, bevel=5, grain=.22, graincell=6, wear=.9, spec=.25, outline=1.5)
def shield(p, c, R):
    p.metal(circ(c, R), STEEL, bevel=R*.17, grain=.05, wear=1, gloss=34, spec=.55); p.metal(circ(c, R*.80), LEATHER, bevel=R*.3, depth=.5, grain=.12, graincell=12, wear=.9, spec=.2, sh=SOFT, tint=lambda s, col, L, d: ramp(L*.95, BLOOD))
    p.metal(''.join(rot(poly([(c[0] - R*.10, c[1] - R*.84), (c[0] + R*.10, c[1] - R*.84), (c[0] + R*.15, c[1]), (c[0] - R*.15, c[1])]), a, c) for a in (45, 135, 225, 315)), STEEL, bevel=R*.09, grain=.05, wear=1, spec=.45, sh=SOFT)
    studs(p, ngon(c, R*.9, 12, .13), R*.05, IRON); p.metal(circ(c, R*.40), BRASS, bevel=R*.1, grain=.1, wear=1, spec=.5); p.metal(circ(c, R*.30), STEEL, bevel=R*.30, grain=.1, wear=1, spec=.9, gloss=40, sh=SOFT)
BR = lambda e: [(88, A-6-e), (134, A-6-e), (146, A-1-e), (150, M-9-e*.8), (170+e*1.5, M), (150, M+9+e*.8), (146, B+1+e), (134, B+6+e), (88, B+6+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for x, h, w in ((212, 11, 15), (188, 17, 17), (162, 24, 19), (134, 31, 21)):   # lames, each tucked under the last
        p.metal(both(f'<path d="M{x-w} {A+4} L{x-w+1} {A-h*.45} C{x-w*.5} {A-h*.95} {x+w*.2} {A-h*1.02} {x+w*1.25} {A-h*1.28} C{x+w*1.0} {A-h*.7} {x+w*.95} {A-h*.3} {x+w} {A+4}Z"/>'), STEEL, bevel=7, grain=.06, graincell=16, wear=1, spec=.5); p.metal(both(circ((x + w*.25, A - h*.5), 2.3)), BRASS, bevel=2.3, grain=.02, spec=.8, outline=.9)
    for a in (-106, -164): blade(p, *c, a, 82, 7.5, STEEL)
    axe(p, *c, -135, 1.12, STEEL, BLOOD); rails(p, 70, 330, corner=True); brace(p, BR, STEEL, LEATHER, ko=dict(grain=.06, graincell=14))
    p.metal(both(circ((140, M), 4.5)), BRASS, bevel=4.5, grain=.05, spec=.8); shield(p, c, 39); return p.finish()
SEAT = lambda W, y, x, k=1: (lambda e: [(W/2, y-15-e), (x-84, y-14-e), (x-70, y-20-e), (x-46, y-12-e), (x-30, y-10-e), (x+e*1.6, y), (x-30, y+10+e), (x-46, y+12+e), (x-70, y+20+e), (x-84, y+14+e), (W/2, y+(22+e)*k)])
def top():
    W, H = 512, 256; c = (256, 146); p = P_(W, H, 31); Y = 176
    for s in (1, -1):
        for d, L in ((70, 176), (52, 150)): blade(p, c[0], c[1] + 8, -90 + s*d, L, 9, STEEL)
    blade(p, c[0], c[1], -90, 136, 11, STEEL)
    for s in (-1, 1):                          # crossed great axes, blades outward
        a = -90 + s*36; q = at(c[0] - s*26, c[1] + 54, a); p.metal(poly([q(0, -5), q(176, -4), q(176, 4), q(0, 5)]), LEATHER, bevel=5, grain=.12, graincell=6, wear=.9, spec=.3)
        h = q(150); axe(p, *h, a + s*90, .98, STEEL, BLOOD); blade(p, *h, a - s*90, 26, 7, STEEL, fuller=False); p.metal(poly([q(128, -8), q(168, -8), q(168, 8), q(128, 8)]), BRASS, bevel=4, grain=.06, wear=1, spec=.5); blade(p, *q(166), a, 22, 5.5, STEEL, fuller=False)
    saddle(p, W, SEAT(W, Y, 452), STEEL, IRON, ko=dict(grain=.06, graincell=14)); p.metal(sym(''.join(circ((x, Y), 4.6) for x in (350, 372, 394)), W), BRASS, bevel=4.6, grain=.04, spec=.8); shield(p, c, 53); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46; axe(p, 160, y - 6, 90, .92, STEEL, BLOOD); saddle(p, W, SEAT(W, y, 276, .9), STEEL, IRON, ko=dict(grain=.06, graincell=14)); p.metal(sym(circ((220, y), 4.4), W), BRASS, bevel=4.4, grain=.04, spec=.8); shield(p, (160, y), 31); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, bounce='#d86a3a')
def edge_v(): return edge_piece(rails, True, seed=72, bounce='#d86a3a')
