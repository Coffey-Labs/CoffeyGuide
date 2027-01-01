# Shaman (Restoration): the stones worn smooth by a stream that runs through the rails; surf on the corners, one clear drop above.
from kit import *
SLATE = [(0, '#05090b'), (.24, '#1b2b31'), (.46, '#3e565e'), (.64, '#6b8890'), (.82, '#a9c5ca'), (1, '#f0fcfc')]
SHELL = [(0, '#1a1712'), (.24, '#5d5848'), (.46, '#a09a86'), (.64, '#d2ccb8'), (.82, '#f4f0e2'), (1, '#ffffff')]
WATER = [(0, '#021c2e'), (.25, '#064a68'), (.45, '#0f8aa0'), (.62, '#3cc8c8'), (.8, '#9cf2e4'), (1, '#f4fffc')]
DROP = [(0, '#02283c'), (.25, '#06607e'), (.45, '#18aebc'), (.62, '#62e8dc'), (.8, '#c8fff2'), (1, '#ffffff')]; G = '#52ead4'
P_ = lambda w, h, s: piece(w, h, s, '#3ad0c0', (1.0, .95, .88)); S_ = variant('shaman', STONE=SLATE, COPPER=SHELL, STORM=DROP, G=G)
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), SLATE, bevel=6, grain=.16, graincell=18, wear=.9, spec=.3); p.recess(f(rect(x0, A + 6, x1, B - 6)), .6, 2); X, Y = p.grid(); U, V = (np.maximum(X, Y), np.minimum(X, Y)) if corner else ((Y, X) if vertical else (X, Y))
    n = fbm(X.shape, 16*SS, 3, 7); ph = 2*math.pi*U/64; mid = M + 2.6*np.sin(ph); w = 6.2 + 1.4*np.sin(ph*2 + 1); d = np.abs(V - mid); m = np.clip((w - d)*SS*.8, 0, 1)*p.a*np.clip((U - x0)*2, 0, 1)
    fl = .5 + .5*np.sin(ph*2 + (V - mid)*.9 + n*5); p.over(ramp(.30 + .30*fl + .22*np.clip((d/w)**3, 0, 1), WATER), m); p.emit(m*.5, G, .5, bloom=4, add=False); foam = np.clip(1.2 - np.abs(d - w + 1.0)/1.0, 0, 1)*p.a*np.clip((U - x0)*2, 0, 1)*np.clip(n*2.2 - .45, 0, 1); p.over(rgb('#eafffa'), foam*.9)
    lips(p, f, x0, x1, SHELL, w=5.5, spec=.45)
    if not corner:
        for c in (0, 128, 256, 384, 512):
            if x0 < c < x1: p.metal(f(f'<ellipse cx="{c}" cy="{M}" rx="12" ry="{(B-A)/2+5}"/>'), SLATE, bevel=9, grain=.10, graincell=14, wear=.9, spec=.5); p.metal(f(circ((c, M), 5)), SHELL, bevel=5, grain=0, spec=1, gloss=50, outline=1)
def wave(p, sp, w, spray=0, seed=0, f=lambda g: g):
    """A curling breaker: dark in the trough, foam along its crest."""
    sp = np.asarray(sp); wd = lambda t: w*(1 - t)**.72*(.82 + .36*math.sin(math.pi*min(1, t*1.4))) + .6
    def t(s, col, L, d): X, Y = s.grid(); n = fbm(X.shape, 6*SS, 3, seed + 3); k = np.clip(1.35 - d/(1.2 + 3.2*n), 0, 1)[..., None]; b = .055*np.sin(d*1.9 + n*3); return ramp(np.clip(L*.92 + b, 0, 1), WATER)*(1 - k*.85) + rgb('#eefffb')*k*.85*np.clip(.55 + L, .4, 1)[..., None]
    p.metal(f(poly(limb(sp, wd))), WATER, bevel=w, profile='round', depth=.85, grain=.06, graincell=12, wear=.5, spec=.8, gloss=26, speccol='#ffffff', outline=1.3, tint=t, bounce=.2); rng = np.random.default_rng(seed); g = ''
    for i in range(spray): a = rng.uniform(0, 2*math.pi); q = sp[-1 - int(rng.uniform(0, len(sp)*.35))] + np.array([math.cos(a), math.sin(a)])*rng.uniform(w*.5, w*1.35); g += circ(q, rng.uniform(1.1, 2.9))
    if g: p.metal(f(g), DROP, bevel=2.4, grain=0, spec=1, gloss=40, outline=.8, shadow=False)
def droplet(p, c, R):
    d = f'M{c[0]} {c[1]-R*2.15} C{c[0]+R*.28} {c[1]-R*1.25} {c[0]+R} {c[1]-R*.72} {c[0]+R} {c[1]} A{R} {R} 0 1 1 {c[0]-R} {c[1]} C{c[0]-R} {c[1]-R*.72} {c[0]-R*.28} {c[1]-R*1.25} {c[0]} {c[1]-R*2.15}Z'; g = f'<path d="{d}"/>'
    p.metal(f'<path d="{d}" stroke="#fff" stroke-width="{R*.32}" stroke-linejoin="round"/>', SHELL, bevel=R*.13, grain=.05, wear=.9, spec=.6); m, dd = p.metal(g, DROP, bevel=R, depth=.3, grain=0, spec=0, outline=1.4, shadow=False); X, Y = p.grid(); u, v = (X - c[0])/R, (Y - c[1])/R; r = np.hypot(u, v); n = fbm(X.shape, R*.5*SS, 3, 9); sw = .5 + .5*np.sin(np.arctan2(v, u)*2 + r*5 + n*4)
    p.over(ramp(np.clip(.28 + .26*sw*(1 - .4*r) + .26*np.clip(v, -.3, 1) + .22*np.clip(r - .55, 0, 1), 0, .95), DROP), m*np.clip(dd/(R*.05 + 1), 0, 1)*.95); p.emit(m*.6, G, .6, bloom=R*.28, add=False)
    hl = np.exp(-(((u + .42)/.15)**2 + ((v + .25)/.34)**2)) + .7*np.exp(-(((u - .40)/.10)**2 + ((v - .48)/.10)**2)); p.over(np.ones(3, np.float32), np.clip(hl, 0, 1)*m*.9)
BR = lambda e: [(88, A-5-e), (122, A-5-e), (142, A-3-e), (156, M-7-e*.6), (173+e*1.5, M), (156, M+7+e*.6), (142, B+3+e), (122, B+5+e), (88, B+5+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for i, (x, L, w) in enumerate(((204, 66, 9), (170, 88, 12), (132, 108, 15))): wave(p, coil(x - 8, A + 6, -62, L, 1.0, 7.8, 1.6), w, 5, i*3); wave(p, coil(A + 6, x - 8, 152, L, -1.0, -7.8, 1.6), w, 5, i*3 + 20)
    for s in (1, -1): wave(p, coil(*at(*c, -135 + s*12)(20), -135 + s*3, 80, s*.6, s*5.6, 1.7), 13, 5, 40 + s)
    rails(p, 70, 330, corner=True); brace(p, BR, SHELL, SLATE); p.metal(both(circ((141, M), 5)), SHELL, bevel=5, grain=0, spec=1, gloss=50, outline=1.1); round_boss(p, c, 38, SHELL, SLATE, SHELL); p.gem(ngon(c, 17.5, 12, .26), DROP, glow=G, seed=5); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-15-e), (x-120, y-14-e), (x-94, y-10-e), (x-70, y-13-e), (x-44, y-6-e), (x+e*1.7, y), (x-44, y+6+e), (x-70, y+13+e), (x-94, y+10+e), (x-120, y+16+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; p = P_(W, H, 31); Y = 176
    for s in (1, -1):
        for x, L, w, a, k in ((162, 84, 13, 24, 8.2), (122, 128, 18, 18, 7.6)): wave(p, coil(256 + s*x, Y + 4, -90 + s*a, L, -s*.6, -s*k, 1.7), w, 6, int(x + s))
        wave(p, coil(256 + s*84, Y + 6, -90 + s*40, 176, -s*1.2, -s*4.6, 1.5), 23, 8, 70 + s)
    saddle(p, W, SEAT(W, Y, 452), SHELL, SLATE)
    for s in (1, -1): p.metal(''.join(circ((256 + s*d, Y), 5) for d in (88, 138)), SHELL, bevel=5, grain=0, spec=1, gloss=50, outline=1.1)
    droplet(p, (256, 138), 44); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): wave(p, coil(160 + s*66, y, 90 - s*20, 62, s*.6, s*7.6, 1.7), 9, 4, 5 + s); wave(p, coil(160 + s*40, y, 90 - s*26, 92, s*.9, s*5.6, 1.6), 13, 4, 15 + s)
    saddle(p, W, SEAT(W, y, 276, 17), SHELL, SLATE); p.metal(sym(circ((222, y), 4.6), W), SHELL, bevel=4.6, grain=0, spec=1, gloss=50, outline=1.1); round_boss(p, (160, y), 31, SHELL, SLATE, SHELL); p.gem(ngon((160, y), 14.5, 12, .26), DROP, glow=G, seed=8); return p.finish()
edge_h, edge_v = edges(rails, '#3ad0c0')
