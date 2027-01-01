# Mage (Arcane): a rune circle of lilac silver, two squares turned on each other, and bolts of raw magic in flight.
from kit import *
LILAC = [(0, '#0b0813'), (.24, '#383050'), (.46, '#756a96'), (.64, '#ada2cc'), (.82, '#e2daf4'), (1, '#ffffff')]
DEEP = [(0, '#070210'), (.3, '#1b0a33'), (.55, '#381a5e'), (.75, '#5f3a8e'), (.92, '#9c78c8'), (1, '#e0ccff')]
GOLD = [(0, '#1c0e03'), (.24, '#604216'), (.46, '#a9803d'), (.64, '#dab76e'), (.82, '#f9e7b2'), (1, '#ffffff')]
ARC = [(0, '#36044a'), (.25, '#861499'), (.45, '#d83cd8'), (.62, '#f688ee'), (.8, '#ffd2fb'), (1, '#ffffff')]; G = '#f070f0'
P_ = lambda w, h, s: piece(w, h, s, '#e060f0', (.94, .90, 1.0))
SIG = ('M0 -7L6 4L-6 4Z', 'M-5 0A5 5 0 1 1 5 0A5 5 0 1 1 -5 0M0 -8L0 8', 'M-6 -5L6 5M-6 5L6 -5M0 -7L0 -3', 'M0 -7L5 0L0 7L-5 0Z', 'M-6 -5Q0 5 6 -5M-4 6L4 6M0 0L0 .2', 'M-6 5L0 -5L6 5M0 1L0 1.2M0 -8L0 -7.8', 'M-6 -3Q0 -9 6 -3M-6 4Q0 10 6 4M0 -1L0 1', 'M4 -6A6.5 6.5 0 1 0 4 6M3 0L3.2 0M7 -3L7 3')
def sigils(p, spots, k=1.0, bloom=5, hue='#ffc4fa'): m = p.mask(''.join(f'<path transform="translate({x} {y}) rotate({r}) scale({k})" d="{SIG[i % 8]}" fill="none" stroke="#fff" stroke-width="1.9" stroke-linejoin="round" stroke-linecap="round"/>' for i, x, y, r in spots)); p.emit(m, hue, 1, bloom=bloom); p.emit(m, G, .6, bloom=bloom*1.5, add=False)
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), DEEP, bevel=5, grain=.10, graincell=18, wear=.5, spec=.35); p.recess(f(rect(x0, A + 6, x1, B - 6)), .5, 2); sp = []; X, Y = p.grid(); n = fbm(X.shape, 22*SS, 4, 9); g = p.mask(f(rect(x0, A + 5, x1, B - 5))); p.over(ramp(.20 + .5*np.clip(n*1.6 - .45, 0, 1), ARC), g*np.clip(n*1.7 - .55, 0, .75))
    for c in range(-128, 768, 128):
        if x0 < c < x1 and not (corner and c < 200): p.metal(f(nova((c, M), 4, 7, 21)), LILAC, bevel=6, profile='ridge', grain=.05, wear=.9, spec=.55); p.gem(ngon((c, M) if not vertical else (M, c), 5, 4, 0), ARC, glow=G, seed=3)
        sp += [((c//128*3 + i) % 8, c + 34 + i*20, M) for i in range(4) if x0 + 6 < c + 34 + i*20 < x1 and not (corner and c + 34 + i*20 < 196)]
    sigils(p, ([(i, x, y, 0) for i, x, y in sp] + [(i, y, x, 0) for i, x, y in sp]) if corner else [(i, y, x, 0) if vertical else (i, x, y, 0) for i, x, y in sp], .82, 4); lips(p, f, x0, x1, LILAC, w=6, spec=.5)
def missile(p, sp, w):
    """A bolt of magic: a bright head dragging a tapering tail."""
    s = np.asarray(sp); m = p.mask(poly(limb(s, lambda t: w*(t**1.5) + .25))); X, Y = p.grid(); d = np.hypot(X - s[0][0], Y - s[0][1]); d = d/np.hypot(*(s[-1] - s[0])); p.emit(m*np.clip(.25 + d, 0, 1), ramp(np.clip(.14 + .56*d, 0, 1), ARC), .95, bloom=w*1.3); h = p.mask(circ(s[-1], w*.95)); p.emit(h, '#ffe2fc', 1, bloom=w*1.6); p.emit(p.mask(nova(s[-1], 4, w*.35, w*2.3)), '#ffffff', .95, bloom=w*.9)
def square(c, r, a, w): o = ngon(c, r, 4, math.radians(a)); i = ngon(c, r - w*1.414, 4, math.radians(a)); return f'<path fill-rule="evenodd" d="M' + 'L'.join(f'{x:.2f} {y:.2f}' for x, y in o) + 'ZM' + 'L'.join(f'{x:.2f} {y:.2f}' for x, y in i) + 'Z"/>'
def ring(c, r, w): return f'<path fill-rule="evenodd" d="M{c[0]-r} {c[1]}a{r} {r} 0 1 0 {2*r} 0a{r} {r} 0 1 0 {-2*r} 0ZM{c[0]-r+w} {c[1]}a{r-w} {r-w} 0 1 0 {2*(r-w)} 0a{r-w} {r-w} 0 1 0 {-2*(r-w)} 0Z"/>'
def circle(p, c, R, n=12, seed=0):
    """The rune circle: sigils between two rings, an octagram, and a star of light."""
    p.metal(circ(c, R), DEEP, bevel=4, grain=.08, graincell=20, spec=.2, tint=lambda s, col, L, d: col*.75); X, Y = p.grid(); r = np.hypot(X - c[0], Y - c[1])/R; p.emit(np.clip(1 - r/.72, 0, 1)**1.5*p.mask(circ(c, R)), G, .55, bloom=R*.2)
    sigils(p, [(i + seed, *at(*c, i*360/n - 90)(R*.84), i*360/n) for i in range(n)], R*.0125, R*.06)
    p.metal(ring(c, R, R*.07), LILAC, bevel=R*.04, grain=.05, wear=1, spec=.6); p.metal(ring(c, R*.74, R*.055), LILAC, bevel=R*.03, grain=.05, wear=1, spec=.6, sh=SOFT); p.metal(square(c, R*.72, 0, R*.06), LILAC, bevel=R*.03, grain=.04, wear=1, spec=.6, sh=SOFT); p.metal(square(c, R*.72, 45, R*.06), GOLD, bevel=R*.03, grain=.04, wear=1, spec=.6, sh=SOFT)
    glowshape(p, nova(c, 8, R*.10, R*.50, alt=.55), ARC, G, bloom=R*.16, hot=R*.03, k=1); p.emit(p.mask(nova(c, 4, R*.05, R*.36)), '#ffffff', 1, bloom=R*.10)
BR = lambda e: [(88, A-5-e), (124, A-5-e), (132, A-9-e), (140, A-5-e), (150, M-7-e*.6), (173+e*1.5, M), (150, M+7+e*.6), (140, B+5+e), (132, B+9+e), (124, B+5+e), (88, B+5+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for x0, L, a, b in ((124, 76, -46, -.7), (154, 70, -38, -.6), (186, 50, -34, -.6)): s = coil(x0, A + 2, a, L, b, b, 1, 50); missile(p, s, 5.2 if x0 < 160 else 4); missile(p, s[:, ::-1], 5.2 if x0 < 160 else 4)
    for r, w, e in ((80, 4, 66), (66, 2.6, 60)): p.metal(arc(c, r, -135 - e, -135 + e, w, .5), LILAC, bevel=w, grain=.04, wear=.9, spec=.65, outline=1.1)
    sigils(p, [(i, *at(*c, -135 + d)(73.5), -45 + d) for i, d in enumerate((-50, -30, -10, 10, 30, 50))], .62, 4)
    for a, k in ((-135, 1.4), (-95, 1), (-175, 1)): t = at(*c, a); L = 116 if k > 1 else 85; p.metal(poly([t(40, 0), t(L*.70, -5.5*k), t(L, 0), t(L*.70, 5.5*k)]), GOLD if k > 1 else LILAC, bevel=6, profile='ridge', grain=.04, wear=.9, spec=.6)
    rails(p, 70, 330, corner=True); brace(p, BR, LILAC, DEEP); p.gem(ngon((139, M), 7, 4), ARC, glow=G, seed=3); p.gem(ngon((M, 139), 7, 4), ARC, glow=G, seed=3); circle(p, c, 39, 8); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-14-e), (x-108, y-13-e), (x-96, y-19-e), (x-84, y-13-e), (x-62, y-9-e), (x-50, y-13-e), (x-36, y-6-e), (x+e*1.7, y), (x-36, y+6+e), (x-50, y+13+e), (x-62, y+9+e), (x-84, y+13+e), (x-96, y+19+e), (x-108, y+14+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; c = (256, 108); p = P_(W, H, 31); Y = 176
    for s in (1, -1):
        for x0, y0, a, L, b, w in ((60, 168, 28, 172, -1.35, 6.5), (84, 172, 50, 132, -1.1, 5.2), (120, 172, 68, 84, -.8, 4)): missile(p, coil(256 + s*x0, y0, -90 + s*a, L, s*-b, s*-b, 1, 60) if 0 else coil(256 + s*x0, y0, -90 + s*a, L, s*b, s*b, 1, 60), w)
    for a, L in ((0, 100), (45, 92), (-45, 92), (90, 96), (-90, 96)): t = at(*c, -90 + a); p.metal(poly([t(60, 0), t(76, -6), t(L + (4 if a else 6), 0), t(76, 6)]), GOLD if a % 90 == 0 else LILAC, bevel=6, profile='ridge', grain=.04, wear=.9, spec=.6)
    saddle(p, W, SEAT(W, Y, 452), LILAC, DEEP)
    for s in (1, -1):
        for d in (100, 146): p.gem(ngon((256 + s*d, Y), 7, 4), ARC, glow=G, seed=d)
    circle(p, c, 75, 12); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): missile(p, coil(160 + s*40, y + 8, 90 - s*40, 66, s*.9, s*.9, 1, 50), 4.4)
    for a in (90, 52, 128): t = at(160, y, a); p.metal(poly([t(24, 0), t(40, -5), t(70 if a == 90 else 56, 0), t(40, 5)]), GOLD if a == 90 else LILAC, bevel=5, profile='ridge', grain=.04, wear=.9, spec=.6)
    saddle(p, W, SEAT(W, y, 276, 17), LILAC, DEEP); p.gem(ngon((222, y), 6.5, 4), ARC, glow=G, seed=8); p.gem(ngon((98, y), 6.5, 4), ARC, glow=G, seed=8); circle(p, (160, y), 33, 8); return p.finish()
edge_h, edge_v = edges(rails, '#e060f0')
