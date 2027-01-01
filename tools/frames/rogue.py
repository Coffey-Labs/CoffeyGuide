# Rogue (Assassination): a rail wrapped like a dagger's grip, thrown knives, and venom on every point.
from kit import *
DARK = [(0, '#050607'), (.24, '#191d20'), (.46, '#3a4145'), (.64, '#69727a'), (.82, '#adb8bd'), (1, '#f6fbfa')]
GRIP = [(0, '#030202'), (.26, '#0e0b0a'), (.5, '#1f1917'), (.7, '#372c28'), (.88, '#655349'), (1, '#b09c8e')]
BRASS = [(0, '#0e0803'), (.24, '#2e1f0c'), (.46, '#5c401a'), (.64, '#8d6a32'), (.82, '#cdab68'), (1, '#fff0c6')]
VENOM = [(0, '#0b1a01'), (.25, '#2c5a05'), (.45, '#68ab0c'), (.62, '#aee82a'), (.8, '#e4ff8a'), (1, '#ffffff')]
P_ = lambda w, h, s: piece(w, h, s, '#8fd020', (.95, .90, 1.0)); G = '#a8f020'
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), GRIP, bevel=4, grain=.1, spec=.1)
    wr = ''.join(poly([(x + 9, A + 2), (x + 23, A + 2), (x + 7, B - 2), (x - 7, B - 2)]) for x in range(-64, 720, 16) if x0 - 10 < x < x1 + 10); p.metal(f(wr), GRIP, bevel=5, grain=.18, graincell=5, wear=.9, spec=.45, gloss=20, outline=1.5, sh=dict(amt=.5, soft=1, dx=.5, dy=.8)); lips(p, f, x0, x1, DARK, w=6, spec=.55, speccol='#eefcff')
    if not corner:
        for c in (128, 384, 640, -128):
            if x0 < c < x1: p.metal(f(poly([(c - 15, M), (c, A - 7), (c + 15, M), (c, B + 7)])), DARK, bevel=6, profile='ridge', grain=.08, wear=.9, spec=.5); p.metal(f(circ((c, M), 4.5)), BRASS, bevel=4.5, grain=.03, spec=.8, outline=1)
def drop(p, x, y, r):
    m = p.mask(f'<path d="M{x} {y-r*2.3} C{x+r*.35} {y-r*1.1} {x+r} {y-r*.6} {x+r} {y} A{r} {r} 0 1 1 {x-r} {y} C{x-r} {y-r*.6} {x-r*.35} {y-r*1.1} {x} {y-r*2.3}Z"/>'); p.metal(m, VENOM, bevel=r, grain=0, spec=.9, outline=.8, shadow=False); p.emit(m, G, .5, bloom=r, add=False)
def dagger(p, x, y, a, L, w, grip=34):
    q = at(x, y, a); blade(p, x, y, a, L, w, DARK, VENOM, .42)
    p.metal(poly([q(-grip, -3.6), q(-2, -4.2), q(-2, 4.2), q(-grip, 3.6)]), GRIP, bevel=4, grain=.2, graincell=4, spec=.3); p.metal(circ(q(-grip - 3), 5.5), BRASS, bevel=5, grain=.05, spec=.8)
    p.metal(poly([q(-3, -w*1.25), q(8, -w*2.0), q(6, -w*.9), q(6, w*.9), q(8, w*2.0), q(-3, w*1.25), q(-6, 0)]), BRASS, bevel=4.5, grain=.08, wear=.9, spec=.6)
BR = lambda e: [(88, A-4-e), (128, A-4-e), (150, A-11-e), (146, M-6), (174+e*1.5, M), (146, M+6), (150, B+11+e), (128, B+4+e), (88, B+4+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for x, L, a in ((214, 36, -44), (190, 50, -50), (165, 64, -56), (138, 76, -62)):
        for X, Y, an in ((x, A + 8, a), (A + 8, x, -90 - a + 0 if 0 else 270 - 90 - a - 90 + 0)): blade(p, X, Y, an, L, 5.6, DARK, VENOM, .34)
    for a in (-110, -160): blade(p, *c, a, 92, 7.5, DARK, VENOM, .34)
    dagger(p, 55, 55, -135, 74, 9.5, 20); rails(p, 70, 330, corner=True); brace(p, BR, DARK, GRIP); p.gem(ngon((139, M), 6.5, 4), VENOM, glow=G, seed=3); p.gem(ngon((M, 139), 6.5, 4), VENOM, glow=G, seed=3)
    round_boss(p, c, 36, DARK, GRIP, BRASS); p.gem(ngon(c, 16.5, 8, .39), VENOM, glow=G, seed=5); return p.finish()
SEAT = lambda W, y, x, d=24: (lambda e: [(W/2, y-13-e), (x-96, y-12-e), (x-74, y-19-e), (x-66, y-7-e), (x+e*1.8, y), (x-66, y+7+e), (x-74, y+19+e), (x-96, y+12+e), (W/2, y+d+e)])
def vial(p, c, R):
    """A glass globe half full of venom."""
    X, Y = p.grid(); u, v = (X - c[0]) / R, (Y - c[1]) / R; r = np.hypot(u, v); m = np.clip((1 - r) * R * SS, 0, 1); p.shadow(m, dx=1, dy=2, soft=2, amt=.8); p.glow *= (1 - .9*m)[..., None]
    z = np.sqrt(np.clip(1 - r*r, 0, 1)); lvl = -.12 + .05 * np.sin(u * 5.5 + .6); liq = np.clip((v - lvl) * R * SS * .5, 0, 1) * m; p.over(ramp(.16 + .16 * z + .10 * np.clip(-v, 0, 1), [(0, '#050805'), (.5, '#26362a'), (1, '#8fb39a')]), m)
    n = fbm(X.shape, 15*SS, 4, 5); p.over(ramp(.30 + .42 * np.clip(v, -.2, 1) + .25 * z + (n - .5) * .5, VENOM), liq); p.emit(liq * .8, G, .6, bloom=9, add=False); sf = np.clip(1.3 - np.abs(v - lvl) * R / 1.6, 0, 1) * m; p.over(rgb('#f2ffc0'), sf * .85)
    rng = np.random.default_rng(3)
    for _ in range(11):
        a, b, s = rng.uniform(-.6, .6), rng.uniform(.05, .75), rng.uniform(.035, .10)
        if a*a + b*b < .72: d = np.hypot(u - a, v - b) / s; p.over(rgb('#f6ffd0'), np.clip(1.25 - np.abs(d - 1) * 2.6, 0, 1) * .8 * m + np.clip(1 - d, 0, 1) * .12)
    p.rgb *= (1 - m * smooth((r - .8) / .2) * .6)[..., None]; hl = np.exp(-(((u + .42)/.15)**2 + ((v + .48)/.22)**2)) + .5 * np.clip(1 - np.abs(r - .88) / .04, 0, 1) * np.clip(u * .7 + v * .7 - .35, 0, 1) * 2; p.over(np.ones(3, np.float32), np.clip(hl, 0, 1) * m * .85)
def top():
    W, H = 512, 256; c = (256, 142); p = P_(W, H, 31); Y = 176
    for s in (1, -1):
        for a, L in ((74, 150), (56, 128)): blade(p, c[0], c[1] + 14, -90 + s*a, L + 14, 8, DARK, VENOM, .3)
    for s in (-1, 1): dagger(p, c[0] + s*33, c[1] - 55, -90 + s*31, 88, 10.5, 30)
    blade(p, c[0], c[1] - 40, -90, 100, 9, DARK, VENOM, .4); saddle(p, W, SEAT(W, Y, 452), DARK, GRIP)
    for s in (1, -1):
        for d in (104, 140): p.gem(ngon((c[0] + s*d, Y), 7, 4), VENOM, glow=G, seed=d)
        for d, y, r in ((66, 216, 4.2), (92, 207, 3.0), (34, 221, 3.2)): drop(p, c[0] + s*d, y, r)
    round_boss(p, c, 57, DARK, GRIP, None, 12); p.metal(circ(c, 43), BRASS, bevel=5, grain=.08, wear=.9, spec=.6, sh=SOFT); vial(p, c, 37.5); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): blade(p, 160 + s*16, y + 4, 90 - s*34, 62, 7.5, DARK, VENOM, .35)
    blade(p, 160, y, 90, 74, 10, DARK, VENOM, .42); saddle(p, W, SEAT(W, y, 276, 16), DARK, GRIP)
    for q in (222, 98): p.gem(ngon((q, y), 7, 4), VENOM, glow=G, seed=q)
    round_boss(p, (160, y), 30, DARK, GRIP, BRASS); p.gem(ngon((160, y), 14, 8, .39), VENOM, glow=G, seed=8); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, bounce='#8fd020')
def edge_v(): return edge_piece(rails, True, seed=72, bounce='#8fd020')
