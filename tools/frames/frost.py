# Frost: cold blue steel, rimed rails, and shards of ice growing out of the corners.
from frame import *
STEEL = [(0, '#05080f'), (.24, '#1b2a40'), (.46, '#466585'), (.64, '#7fa4c0'), (.82, '#c6deec'), (1, '#ffffff')]
NAVY = [(0, '#02050b'), (.3, '#0a1628'), (.55, '#183252'), (.75, '#336088'), (.92, '#83b4d6'), (1, '#e8f8ff')]
ICE = [(0, '#082046'), (.22, '#17508f'), (.44, '#3f95d0'), (.62, '#83cbee'), (.8, '#c9f0fc'), (1, '#ffffff')]
SAPH = [(0, '#04143a'), (.25, '#0d3f94'), (.45, '#1f7fe0'), (.62, '#5cc0ff'), (.8, '#b8ecff'), (1, '#ffffff')]
RIME = [(0, '#1a5fa8'), (.4, '#6cc4f4'), (.75, '#d4f5ff'), (1, '#ffffff')]
M = (A + B) / 2; K = dict(bounce='#4aa6ff')
def P_(w, h, seed): p = Piece(w, h, seed=seed, **K); p.cool = (1.0, .96, .84); return p
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v))
    p.metal(f(rect(x0, A, x1, B)), NAVY, bevel=5, grain=.2, graincell=20, wear=.6, spec=.7, gloss=30, speccol='#dff4ff'); p.recess(f(rect(x0, A + 7, x1, B - 7)), .45, 2)
    seam(p, x0, vertical, corner, 177, RIME, .75, 22, .5, 1.3, 3); lips(p, f, x0, x1, STEEL, spec=.55, speccol='#ffffff')
    # Rime: frost creeping in from the lips.
    X, Y = p.grid(); n = fbm(X.shape, 10*SS, 5, 404, .65); V = np.minimum(np.abs(Y - A), np.abs(Y - B)) if not vertical else np.minimum(np.abs(X - A), np.abs(X - B))
    if corner: V = np.minimum(V, np.minimum(np.abs(X - A), np.abs(X - B)))
    p.over(rgb('#eaf8ff'), np.clip((n - .50 - V * .018) * 9, 0, .75) * p.mask(f(rect(x0, A - 2, x1, B + 2))))
def hexboss(p, c, R):
    h = lambda r: poly(ngon(c, r, 6, math.pi / 6)); arms = ''
    for i in range(6):
        a = i * math.pi / 3 + math.pi / 2; q = lambda r, b=0.0: (c[0] + r * math.cos(a) - b * math.sin(a), c[1] + r * math.sin(a) + b * math.cos(a))
        arms += poly([q(R*.7, -3.4), q(R*1.22, -2.6), q(R*1.4), q(R*1.22, 2.6), q(R*.7, 3.4)])
    p.metal(arms, STEEL, bevel=3, grain=.05, spec=.6, profile='ridge'); p.metal(h(R), STEEL, bevel=6, grain=.07, wear=.9, gloss=34, spec=.55, speccol='#ffffff')
    p.metal(h(R*.82), NAVY, bevel=6, grain=.15, graincell=14, wear=.9, profile='step', sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5)); p.metal(h(R*.62), STEEL, bevel=4, grain=.06, wear=.9, spec=.7, speccol='#ffffff')
def corner():
    p = P_(256, 256, 11)
    for x, L, w, a in ((214, 20, 5, -66), (196, 34, 7, -72), (176, 30, 7, -62), (160, 52, 9, -74), (140, 44, 9, -63), (122, 62, 11, -76)):
        shard(p, x, A + 6, a, L, w, ICE, seed=int(x)); shard(p, A + 6, x, 90 - a, L, w, ICE, seed=int(x) + 1)
    for a, L, w, r in ((-112, 84, 11, 0), (-158, 84, 11, 0), (-92, 60, 9, 4), (-178, 60, 9, 4), (-135, 112, 16, 0), (-122, 66, 9, 6), (-148, 64, 9, 6)): shard(p, 88, 88, a, L, w, ICE, seed=int(-a), glow='#7fd0ff')
    rails(p, 70, 330, corner=True)
    br = lambda e: poly([(88, A-5-e), (140, A-5-e), (150, A-e*.5), (176+e*1.6, M), (150, B+e*.5), (140, B+5+e), (88, B+5+e)])
    p.metal(both(br(0)), STEEL, bevel=6, grain=.07, wear=.9, gloss=34, spec=.5, speccol='#ffffff'); p.metal(both(br(-7)), NAVY, bevel=5, grain=.2, graincell=14, wear=.9, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5))
    for q in (ngon((143, M), 7, 4), ngon((M, 143), 7, 4)): p.gem(q, SAPH, glow='#4ab0ff', seed=4)
    hexboss(p, (88, 88), 36); p.gem(ngon((88, 88), 17.5, 6, math.pi/6), SAPH, sub=2, glow='#4ab0ff', seed=5); return p.finish()
def seat(p, W, y, stops, inner, x=452, **k):
    s = lambda e: sym(poly([(W/2, y-16-e), (x-60, y-13-e), (x-40, y-6-e), (x-16, y-5-e), (x+e*1.6, y), (x-16, y+5+e), (x-40, y+6+e), (x-60, y+13+e), (x-104, y+15+e), (x-124, y+24+e), (W/2, y+28+e)]), W)
    p.metal(s(4), stops, bevel=6, grain=.07, wear=.9, gloss=34, spec=.5); p.metal(s(-3.5), inner, bevel=6, grain=.2, graincell=14, wear=.9, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5), **k)
def top():
    W, H = 512, 256; c = (256, 148); p = P_(W, H, 31); Y = 176
    for dx, L, w, a in ((168, 30, 7, 26), (146, 48, 9, 20), (124, 44, 8, 30), (104, 72, 11, 18), (82, 66, 10, 28), (62, 104, 14, 14), (40, 92, 12, 24), (22, 124, 14, 9)):
        for s in (1, -1): shard(p, c[0] + s*dx, Y - 4, -90 + s*a, L, w, ICE, seed=int(dx) + s)
    shard(p, c[0], Y - 10, -90, 160, 17, ICE, seed=77, skew=.1, glow='#7fd0ff')
    for dx, L in ((60, 34), (78, 22), (96, 40), (115, 20), (134, 28), (152, 14)):   # icicles under the seat
        for s in (1, -1): p.metal(poly(limb([(c[0]+s*dx, Y+12), (c[0]+s*dx+.6, Y+20+L*.5), (c[0]+s*dx, Y+20+L)], lambda t: 5.5*(1-t)**.8+.2)), ICE, bevel=5, grain=.05, spec=.9, speccol='#ffffff', bounce=.3, outline=1)
    seat(p, W, Y, STEEL, NAVY)
    for d in (100, 140):
        for s in (1, -1): p.gem(ngon((c[0] + s*d, Y), 7.5, 4), SAPH, glow='#4ab0ff', seed=d)
    hexboss(p, c, 56)
    fl = ''                                                                 # snowflake set into the medallion
    for i in range(6):
        a = i * math.pi / 3 + math.pi / 2; q = lambda r, b=0.0: (c[0] + r*math.cos(a) - b*math.sin(a), c[1] + r*math.sin(a) + b*math.cos(a)); l = lambda u, v: f'<path d="M{u[0]} {u[1]}L{v[0]} {v[1]}" stroke="#fff" stroke-width="3" stroke-linecap="round"/>'
        fl += l(c, q(29)) + l(q(13), q(20, 8)) + l(q(13), q(20, -8)) + l(q(21), q(26, 6)) + l(q(21), q(26, -6))
    m = p.mask(poly(ngon(c, 33, 6, math.pi/6))); p.metal(m, NAVY, bevel=5, grain=.1, spec=.4, outline=2); fm = p.mask(fl); p.metal(fm, ICE, bevel=1.5, grain=.02, spec=.8, outline=0); p.emit(fm, '#bfeeff', .5, bloom=5)
    p.gem(ngon(c, 8, 6, math.pi/6), SAPH, glow='#4ab0ff', seed=3); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for dx, L, a in ((58, 34, 24), (38, 50, 16), (19, 62, 9)):
        for s in (1, -1): shard(p, 160 + s*dx, y + 4, 90 - s*a, L, 9, ICE, seed=dx + s)
    w = lambda e: sym(poly([(160, y-16-e), (226, y-13-e), (246, y-5-e), (276+e*1.6, y), (246, y+5+e), (226, y+13+e), (160, y+20+e)]), W)
    p.metal(w(4), STEEL, bevel=6, grain=.07, wear=.9, gloss=34, spec=.5); p.metal(w(-4), NAVY, bevel=6, grain=.2, graincell=14, wear=.9, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5))
    for q in (222, 98): p.gem(ngon((q, y), 7.5, 4), SAPH, glow='#4ab0ff', seed=q)
    hexboss(p, (160, y + 2), 30); p.gem(ngon((160, y + 2), 15, 6, math.pi/6), SAPH, sub=2, glow='#4ab0ff', seed=8); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, **K)
def edge_v(): return edge_piece(rails, True, seed=72, **K)
