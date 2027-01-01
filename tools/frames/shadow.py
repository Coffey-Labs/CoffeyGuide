# Shadow: tarnished void-steel and obsidian, thorns on the rails, tentacles round a watching eye.
from frame import *
STEEL = [(0, '#040206'), (.24, '#181022'), (.46, '#3b2d52'), (.64, '#6a568c'), (.82, '#ab97cf'), (1, '#f0e6ff')]
OBS = [(0, '#020104'), (.3, '#0b0712'), (.55, '#1b122b'), (.75, '#362750'), (.92, '#7a62a8'), (1, '#dccbff')]
FLESH = [(0, '#0b0212'), (.24, '#2c0c42'), (.46, '#5b2083'), (.64, '#9144c0'), (.82, '#cd8bee'), (1, '#f8e2ff')]
VOID = [(0, '#2a0060'), (.4, '#7d22e6'), (.72, '#cb74ff'), (1, '#f8e4ff')]
AME = [(0, '#14032c'), (.25, '#431080'), (.45, '#8a2fe0'), (.62, '#c474ff'), (.8, '#ecc4ff'), (1, '#ffffff')]
M = (A + B) / 2; K = dict(bounce='#a040ff')
def P_(w, h, seed): p = Piece(w, h, seed=seed, **K); p.cool = (.95, 1.0, .84); return p
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v))
    p.metal(f(rect(x0, A, x1, B)), OBS, bevel=5, grain=.28, graincell=16, wear=.8, spec=.7, gloss=30, speccol='#d8c0ff'); p.recess(f(rect(x0, A + 7, x1, B - 7)), .5, 2)
    seam(p, x0, vertical, corner, 277, VOID, .9, 20, .7, 2.0, 4.5); lips(p, f, x0, x1, STEEL, spec=.45, speccol='#e8dcff', grain=.14)
def thorn(x, y, h, lean, w): return poly(limb(bez([(x, y + 6), (x + lean*.1, y - h*.5), (x + lean, y - h)], 30), lambda t: w * (1 - t) ** .9 + .1))
def arm(x, y, a, L, k0, k1, w, pw=2.2): return poly(limb(coil(x, y, a, L, k0, k1, pw), lambda t: w * (1 - t) ** .8 * (1 + .25 * math.sin(math.pi * min(1, t*1.6))) + .5))
def tent(p, g, bevel=9): p.metal(g, FLESH, bevel=bevel, profile='round', depth=1.1, grain=.13, graincell=9, wear=.6, spec=.75, gloss=30, speccol='#f4dcff', outline=1.6, bounce=.3)
def suckers(p, spine, w, f=lambda g: g, side=1):
    s = np.asarray(spine); d = np.gradient(s, axis=0); d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9; n = np.stack([-d[:, 1], d[:, 0]], 1) * side; g = ''
    for i in range(12, 62, 6):
        t = i / 70; r = w * (1 - t) ** .8 * .34; q = s[i] + n[i] * w * (1 - t) ** .8 * .5
        if r > .9: g += circ(q, r)
    p.metal(f(g), [(0, '#1a0628'), (.5, '#8a4fb0'), (1, '#f3c9ff')], bevel=2, grain=.02, spec=.5, outline=.9, sh=dict(amt=.5, soft=.8, dx=.3, dy=.6))
def eye(p, c, R, lid=True):
    """A slit-pupilled eye: streaked iris, wet highlight."""
    X, Y = p.grid(); u, v = (X - c[0]) / R, (Y - c[1]) / R; r = np.hypot(u, v); th = np.arctan2(v, u); m = np.clip((1 - r) * R * SS, 0, 1)
    rng = np.random.default_rng(4); a = np.linspace(-math.pi, math.pi, 181); st = rng.random(181); st[-1] = st[0]; streak = np.interp(th, a, st)
    T = .88 - r * .78 + (streak - .5) * .30 * np.clip(r * 1.5, 0, 1) + .18 * np.clip(v, 0, 1); col = ramp(T, AME) * (1 - .55 * np.clip(-v - .35, 0, 1))[..., None]
    p.over(col, m); p.emit(m * np.clip(1.1 - r, 0, 1), '#a848ff', .7, bloom=R * .3, add=False)
    slit = np.clip((1 - (np.abs(u) / .17) - (v / .82) ** 2) * 9, 0, 1) * m; p.over(rgb('#08020e'), slit)
    p.rgb *= (1 - m * smooth((r - .78) / .22) * .75)[..., None]
    hl = np.exp(-(((u + .34)/.17)**2 + ((v + .42)/.10)**2)) + .4 * np.exp(-(((u - .3)/.09)**2 + ((v - .4)/.07)**2)); p.over(np.array([1, .96, 1], np.float32), np.clip(hl, 0, 1) * m * .9)
def ring(p, c, R):
    p.metal(star(c, 8, R*.85, R*1.42, .2, math.pi/8), STEEL, bevel=5, profile='ridge', grain=.12, wear=.9, spec=.4); p.metal(circ(c, R), STEEL, bevel=6, grain=.14, wear=1, gloss=34, spec=.45, speccol='#e8dcff')
    p.metal(circ(c, R*.8), OBS, bevel=6, grain=.2, graincell=12, wear=.9, profile='step', sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5)); p.metal(circ(c, R*.64), STEEL, bevel=3.5, grain=.1, wear=.9, spec=.6)
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    p.metal(both(''.join(thorn(x, A + 2, h, l, w) for x, h, l, w in ((134, 40, 14, 8), (158, 30, 13, 7), (181, 22, 11, 6), (202, 15, 9, 5)))), STEEL, bevel=6, profile='ridge', grain=.14, wear=1, spec=.45)
    a1 = (102, 80, -42, 112, -1.3, 8.5); a2 = (84, 84, -93, 74, -.8, 9.0); a3 = (84, 84, -135, 96, .8, -9.5)
    for a, w in ((a1, 10), (a2, 10)): tent(p, both(arm(*a, w))); suckers(p, coil(*a, 2.2), w, both, 1)
    tent(p, arm(*a3, 13), 11); suckers(p, coil(*a3, 2.2), 13, side=-1)
    rails(p, 70, 330, corner=True)
    br = lambda e: poly([(88, A-5-e), (132, A-5-e), (152, A-9-e), (147, A+4), (172+e*1.5, M), (147, B-4), (152, B+9+e), (132, B+5+e), (88, B+5+e)])
    p.metal(both(br(0)), STEEL, bevel=6, grain=.14, wear=1, gloss=34, spec=.4); p.gem(ngon((139, M), 7, 4), AME, glow='#a040ff', seed=4); p.gem(ngon((M, 139), 7, 4), AME, glow='#a040ff', seed=4)
    a4 = (100, 104, 45, 74, .5, 9.5); tent(p, arm(*a4, 8), 7); suckers(p, coil(*a4, 2.2), 8)
    ring(p, c, 36); eye(p, c, 20); return p.finish()
def top():
    from frost import seat
    W, H = 512, 256; c = (256, 138); p = P_(W, H, 31); Y = 176; S = lambda g: sym(g, W)
    p.metal(S(''.join(thorn(x, Y - 8, h, l, w) for x, h, l, w in ((318, 62, 18, 11), (346, 48, 18, 10), (373, 36, 16, 9), (398, 26, 14, 8), (420, 17, 11, 6)))), STEEL, bevel=7, profile='ridge', grain=.14, wear=1, spec=.45)
    for a, w in (((280, 150, -22, 236, -.9, 9.0), 14), ((276, 130, -46, 170, 1.0, -9.5), 14), ((266, 112, -72, 118, -.6, 8.5), 12)): tent(p, S(arm(*a, w)), 11); suckers(p, coil(*a, 2.2), w, S, 1 if a[5] > 0 else -1)
    seat(p, W, Y, STEEL, OBS)
    for d in (112, 150):
        for s in (1, -1): p.gem(ngon((c[0] + s*d, Y), 7.5, 4), AME, glow='#a040ff', seed=d)
    ring(p, c, 60)
    eye(p, c, 36)
    lid = lambda s: f'<path d="M{c[0]-39} {c[1]} A39 39 0 0 {1 if s < 0 else 0} {c[0]+39} {c[1]} Q{c[0]} {c[1]+s*(34 if s < 0 else 40)} {c[0]-39} {c[1]}Z"/>'
    p.metal(lid(-1), FLESH, bevel=5, grain=.15, graincell=8, spec=.6, wear=.8, sh=dict(amt=.8, soft=2, dx=.5, dy=2.5)); p.metal(lid(1), FLESH, bevel=5, grain=.15, graincell=8, spec=.6, wear=.8); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46; c = (160, y + 2); S = lambda g: sym(g, W)
    for a, w in (((172, y + 6, 40, 118, .7, -9.0), 9), ((166, y + 10, 74, 84, .5, -8.0), 9)): tent(p, S(arm(*a, w)), 8); suckers(p, coil(*a, 2.2), w, S, -1)
    w = lambda e: S(poly([(160, y-16-e), (222, y-13-e), (246, y-18-e), (240, y-7), (276+e*1.6, y), (240, y+7), (246, y+18+e), (222, y+13+e), (160, y+18+e)]))
    p.metal(w(4), STEEL, bevel=6, grain=.14, wear=1, gloss=34, spec=.4); p.metal(S(poly([(160, y-12), (220, y-9), (232, y), (220, y+9), (160, y+14)])), OBS, bevel=6, grain=.2, graincell=12, wear=.9, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5))
    for q in (220, 100): p.gem(ngon((q, y), 7.5, 4), AME, glow='#a040ff', seed=q)
    ring(p, c, 30); eye(p, c, 17); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, **K)
def edge_v(): return edge_piece(rails, True, seed=72, **K)
