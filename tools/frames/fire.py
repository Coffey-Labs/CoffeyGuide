# Fire: black forge-iron with molten seams and burnished gold trim, with a mane of flame burning off the corners.
from frame import *
GOLD = [(0, '#150502'), (.24, '#431708'), (.46, '#833c13'), (.64, '#b96d22'), (.82, '#e8ab4c'), (1, '#ffe9ae')]
IRON = [(0, '#050304'), (.3, '#171011'), (.55, '#33221f'), (.75, '#5f403a'), (.92, '#9a705f'), (1, '#dcb499')]
DEEP = [(0, '#1e0201'), (.3, '#560b03'), (.52, '#961d05'), (.72, '#d2430a'), (.9, '#f58424'), (1, '#ffc46a')]
MID = [(0, '#3d0602'), (.28, '#9c1e04'), (.5, '#e0500a'), (.7, '#f98a1a'), (.88, '#ffc550'), (1, '#fff0b0')]
HOT = [(0, '#7c1a02'), (.28, '#d9530a'), (.5, '#fb9a20'), (.7, '#ffcb4e'), (.88, '#ffec9a'), (1, '#fffbe2')]
RUBY = [(0, '#2a0303'), (.25, '#7c0a05'), (.45, '#cf2a08'), (.62, '#ff6a14'), (.8, '#ffb640'), (1, '#fff0b8')]
LAVA = [(0, '#5a0a00'), (.35, '#d83400'), (.65, '#ff8a10'), (1, '#ffe98a')]
M = (A + B) / 2
def rails(p, x0, x1, vertical=False, corner=False, ends=(0, TILE)):
    f = both if corner else (swap if vertical else (lambda v: v))
    p.metal(f(rect(x0, A, x1, B)), IRON, bevel=5, grain=.32, graincell=13, wear=.7)
    p.recess(f(rect(x0, A + 7, x1, B - 7)), .5, 2)
    X, Y = p.grid(); n = fbm(X.shape, 19*SS, 4, 77); n2 = fbm(X.shape, 7*SS, 3, 78)
    def one(U, V):
        pin = np.clip(np.minimum(np.abs(U - ends[0]), np.abs(U - ends[1])) / 26, 0, 1) if not corner else np.clip(np.abs(U - 256) / 26, 0, 1)
        w = .9 + 2.4 * np.clip(n2 * 1.9 - .6, 0, 1) * pin
        return np.clip(1.25 - np.abs(V - M - (n - .5) * 18 * pin) / w, 0, 1) * np.clip((U - x0) * 2, 0, 1)
    m = np.maximum(one(X, Y), one(Y, X)) if corner else (one(Y, X) if vertical else one(X, Y))
    p.emit(m * p.a, ramp(m * .7 + n2 * .35, LAVA), .95, bloom=4.5)
    for y0, y1 in ((A - 2, A + 5.5), (B - 5.5, B + 2)):
        p.metal(f(rect(x0, y0, x1, y1)), GOLD, bevel=3.8, grain=.08, wear=.8, gloss=40, spec=.4, sh=dict(amt=.6, soft=2, dx=1, dy=1.6))
def lick(x, y, h, lean, w, curl=.35):
    """One lick of flame rising h from (x, y): it bellies one way, then whips over to its tip."""
    s = chain(((x, y + 6), (x - lean*.15, y - h*.28), (x - lean*.25, y - h*.42), (x + lean*.25, y - h*.66)), ((x + lean*.25, y - h*.66), (x + lean*.62, y - h*.84), (x + lean*(.62 + curl*.2), y - h*.96), (x + lean*(.5 + curl), y - h*1.08)))
    return poly(limb(s, lambda t: w * (1 - t) ** 1.15 * (1 + .55 * math.sin(math.pi * min(1, t * 1.5))) + .15))
def fire(p, g, stops, y_hot, reach, bevel=9, k=.16, up=(0, -1), **kw):
    """Carved flame, hotter toward its base line."""
    def t(s, col, L, d):
        X, Y = s.grid(); q = np.clip(((X * up[0] + Y * up[1]) - y_hot) / reach, 0, 1); return ramp(np.clip(L + k * (1 - 2 * q), 0, 1), stops)
    p.metal(g, stops, bevel=bevel, profile='ridge', depth=1.1, grain=.09, graincell=15, wear=.7, spec=.28, gloss=16, outline=1.5, tint=t, bounce=.12, **kw)
def mane(p, licks, stops, f=lambda g: g, base=A, reach=70, **kw): fire(p, f(''.join(lick(*l) for l in licks)), stops, -base, reach, **kw)
def corner():
    p = Piece(256, 256, bounce='#ff5a10', seed=11); Y = A + 2
    back = [(112, Y, 58, 26, 13), (138, Y, 46, 28, 12), (163, Y, 34, 26, 10), (186, Y, 23, 22, 8), (206, Y, 13, 16, 6)]
    front = [(104, Y, 40, 20, 10), (126, Y, 31, 22, 9), (149, Y, 24, 20, 8), (172, Y, 15, 16, 6)]
    hot = [(100, Y, 24, 13, 7), (118, Y, 18, 14, 6), (138, Y, 13, 13, 5)]
    def radial(s, stops, k):
        def t(s, col, L, d):
            X, Y_ = s.grid(); q = np.clip((A - np.minimum(X, Y_)) / 66, 0, 1); return ramp(np.clip(L + k * (1 - 2*q), 0, 1), stops)
        return t
    def M2(licks, stops, extra='', bevel=9, k=.16): p.metal(both(''.join(lick(*l) for l in licks)) + extra, stops, bevel=bevel, profile='ridge', depth=1.1, grain=.09, graincell=15, wear=.7, spec=.28, gloss=16, outline=1.5, tint=radial(p, stops, k), bounce=.12)
    rot = lambda g, a, c=(88, 88): f'<g transform="rotate({a} {c[0]} {c[1]})">{g}</g>'
    big = rot(lick(88, 62, 74, 16, 17), -45) + rot(lick(82, 66, 62, -18, 13), -68) + rot(lick(96, 66, 62, 18, 13), -22)
    M2(back, DEEP, big, 11); M2(front, MID, rot(lick(88, 62, 52, 12, 13), -45) + rot(lick(84, 66, 42, -14, 10), -70) + rot(lick(94, 66, 42, 14, 10), -20), 9)
    M2(hot, HOT, rot(lick(88, 62, 34, 8, 9), -45), 7)
    rails(p, 70, 330, corner=True)
    # A gold bracket carries the boss down both rails.
    br = lambda: poly([(88, A-5), (150, A-5), (163, M-5), (176, M), (163, M+5), (150, B+5), (88, B+5)])
    p.metal(both(br()), GOLD, bevel=6, grain=.09, wear=.9, gloss=34, spec=.4)
    p.metal(both(poly([(88, A+2), (146, A+2), (157, M), (146, B-2), (88, B-2)])), IRON, bevel=5, grain=.3, graincell=12, wear=.9, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5))
    p.gem([(139, M), (145, M-6), (153, M), (145, M+6)], RUBY, glow='#ff6a18', seed=2); p.gem([(M, 139), (M-6, 145), (M, 153), (M+6, 145)], RUBY, glow='#ff6a18', seed=2)
    boss(p, (88, 88), 37); return p.finish()
def boss(p, c, R):
    def octo(R, k=.44): return [(c[0] + x * R, c[1] + y * R) for x, y in ((-k,-1),(k,-1),(1,-k),(1,k),(k,1),(-k,1),(-1,k),(-1,-k))]
    dia = lambda R: [(c[0] + R * math.sin(a), c[1] - R * math.cos(a)) for a in np.arange(8) * math.pi / 4]
    p.metal(poly(octo(R)), GOLD, bevel=6, grain=.09, wear=.9, gloss=34, spec=.45)
    p.metal(poly(octo(R*.82)), IRON, bevel=7, grain=.3, graincell=12, wear=1, profile='step', sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5))
    for a in np.arange(4) * math.pi / 2 + math.pi / 4:
        p.metal(f'<circle cx="{c[0]+R*.66*math.sin(a)}" cy="{c[1]-R*.66*math.cos(a)}" r="{R*.085}"/>', GOLD, bevel=R*.085, grain=.05, spec=.8, outline=1)
    p.metal(poly(dia(R*.6)), GOLD, bevel=4.5, grain=.08, wear=.9, gloss=40, spec=.6); p.gem(dia(R*.46), RUBY, glow='#ff6a18', seed=5)
def top():
    W, H = 512, 256; c = (256, 150); p = Piece(W, H, bounce='#ff5a10', seed=31); S = lambda g: sym(g, W); Y = 176
    arc = lambda x: Y - 0.0006 * (x - 256) ** 2 * 0
    back = [(292, Y, 138, 34, 19), (322, Y, 112, 44, 18), (353, Y, 84, 48, 16), (384, Y, 60, 46, 14), (413, Y, 39, 40, 11), (438, Y, 21, 30, 8)]
    front = [(286, Y, 96, 24, 15), (312, Y, 78, 32, 14), (340, Y, 58, 36, 12), (368, Y, 42, 34, 11), (396, Y, 26, 28, 8)]
    hot = [(284, Y, 58, 15, 10), (306, Y, 46, 20, 10), (330, Y, 35, 22, 9), (356, Y, 24, 22, 7)]
    fire(p, S(''.join(lick(*l) for l in back) + lick(262, 120, 104, 10, 15)), DEEP, -Y, 140, 12)
    fire(p, S(''.join(lick(*l) for l in front) + lick(260, 120, 76, 8, 12)), MID, -Y, 105, 10); fire(p, S(''.join(lick(*l) for l in hot)), HOT, -Y, 70, 8)
    # Seat: a gold and iron bracket that locks onto the rail.
    seat = lambda e, x: [(256, Y-14-e), (x-46, Y-12-e), (x-14, Y-6-e), (x+e, Y), (x-14, Y+6+e), (x-60, Y+12+e), (x-96, Y+22+e), (256, Y+26+e)]
    p.metal(S(poly(seat(4, 452))), GOLD, bevel=6, grain=.09, wear=.9, gloss=34, spec=.4); p.metal(S(poly(seat(-3.5, 440))), IRON, bevel=6, grain=.3, graincell=12, wear=.9, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5))
    for x in (348, 390):
        for q in (x, W - x): p.gem([(q, Y-7), (q+9, Y), (q, Y+7), (q-9, Y)], RUBY, glow='#ff6a18', seed=int(q))
    orb(p, c, 60); return p.finish()
def orb(p, c, R):
    """The comet: a molten ball breaking through its crust, in a gold ring."""
    C = lambda r: f'<circle cx="{c[0]}" cy="{c[1]}" r="{r}"/>'
    teeth = ''.join(poly([(c[0] + r * math.sin(a), c[1] - r * math.cos(a)) for r, a in ((R-3, k - .17), (R + 11, k), (R-3, k + .17))]) for k in np.arange(8) * math.pi / 4)
    p.metal(teeth, GOLD, bevel=6, profile='ridge', grain=.08, spec=.4); p.metal(C(R), GOLD, bevel=8, grain=.09, wear=.9, gloss=34, spec=.45)
    p.metal(C(R*.84), IRON, bevel=5, grain=.3, profile='step', wear=.9, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5))
    for a in np.arange(8) * math.pi / 4 + math.pi / 8: p.metal(f'<circle cx="{c[0]+R*.92*math.sin(a)}" cy="{c[1]-R*.92*math.cos(a)}" r="3"/>', IRON, bevel=3, grain=.05, spec=.7, outline=1)
    r = R * .7; X, Y = p.grid(); u, v = (X - c[0]) / r, (Y - c[1]) / r; z = np.sqrt(np.clip(1 - u*u - v*v, 0, 1))
    m, d = p.metal(C(r), DEEP, bevel=r, grain=.5, graincell=15, wear=1, spec=.25, outline=2.5, tint=lambda s, col, L, d: ramp(L * .55 - .05, DEEP), sh=dict(amt=.9, soft=2, dx=1.5, dy=2))
    bu, bv = u * (1 + .5 * (1 - z)), v * (1 + .5 * (1 - z)); n = fbm(X.shape, 20*SS, 4, 9); n2 = fbm(X.shape, 11*SS, 3, 19)
    cr = np.maximum(np.clip(1.2 - np.abs(n - .5) / .03, 0, 1), np.clip(1.1 - np.abs(n2 - .52) / .018, 0, 1) * .8) * m; heat = np.clip(.45 + .75 * (v * .8 + u * .25) + .15, .18, 1.1)
    p.emit(cr * heat, ramp(cr * .55 + heat * .4, LAVA), 1, bloom=5)
    g = np.exp(-(((u + .36)/.24)**2 + ((v + .46)/.12)**2)) * m; p.over(np.array([1, .9, .75], np.float32), g * .5)
    rim = np.clip(1 - z, 0, 1) ** 2.5 * np.clip(v * .8 + .3, 0, 1) * m; p.emit(rim * .8, '#ff7a1c', .7, bloom=4)
def bottom():
    W, H = 320, 128; p = Piece(W, H, bounce='#ff5a10', seed=51); S = lambda g: sym(g, W); y = 46
    w = lambda e: [(160, y-16-e), (232, y-12-e), (262, y-4-e), (276+e*1.5, y), (262, y+4+e), (226, y+13+e), (200, y+30+e), (160, y+58+e*1.4)]
    p.metal(S(poly(w(4))), GOLD, bevel=6, grain=.09, wear=.9, gloss=34, spec=.4); p.metal(S(poly(w(-4))), IRON, bevel=6, grain=.3, graincell=12, wear=.9, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5))
    for q in (226, 94): p.gem([(q, y-6), (q+9, y), (q, y+6), (q-9, y)], RUBY, glow='#ff6a18', seed=q)
    st = lambda R: [(160, y-R*.95), (160+R*.8, y-R*.2), (160+R*.55, y+R*.7), (160, y+R*1.45), (160-R*.55, y+R*.7), (160-R*.8, y-R*.2)]
    p.metal(poly(st(29)), GOLD, bevel=5, grain=.08, wear=.9, spec=.6); p.gem(st(21.5), RUBY, glow='#ff6a18', seed=8); return p.finish()
def edge_h(): return edge_piece(rails, False, bounce='#ff5a10', seed=71)
def edge_v(): return edge_piece(rails, True, bounce='#ff5a10', seed=72)
TOPY = 176 / 256; BOTY = 46 / 128
BASE = ('#1d100c', '#0d0807'); GLOW = '#ff7a2a'; INK = '#ffb45a'
