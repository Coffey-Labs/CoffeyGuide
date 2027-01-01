# Priest (Discipline): pearl and silver holding domes of blue ward-light, a shield of will inside turning rings.
from kit import *
SILVER = [(0, '#090b10'), (.24, '#333a47'), (.46, '#70798a'), (.64, '#abb5c3'), (.82, '#e2e9f0'), (1, '#ffffff')]
PEARL = [(0, '#20222b'), (.24, '#6f7484'), (.46, '#abb1c0'), (.64, '#d6dbe5'), (.82, '#f4f6fa'), (1, '#ffffff')]
GILT = [(0, '#1a1006'), (.24, '#5b431d'), (.46, '#a08148'), (.64, '#d2b67c'), (.82, '#f5e5bd'), (1, '#ffffff')]
WARD = [(0, '#051d3d'), (.25, '#11518f'), (.45, '#3a9ce2'), (.62, '#8ad2fb'), (.8, '#d8f3ff'), (1, '#ffffff')]
P_ = lambda w, h, s: piece(w, h, s, '#8fd0ff', (1, .97, .90)); G = '#8ad8ff'
WORDS = ('M-5 4Q-5 -6 3 -5L3 1M-1 5L4 5', 'M0 -7L0 7M-4 -3Q0 1 4 -3M-4 3Q0 7 4 3', 'M-5 1A5 5 0 1 1 3 4M0 -.3L0 .3', 'M-4 -6L4 -2L-4 2L4 6', 'M0 -6L5 0L0 6L-5 0ZM0 -.3L0 .3', 'M-5 -4L5 -4M0 -4L0 1M-4 6Q0 0 4 6', 'M-5 -5Q5 -5 4 0T-4 6M-5 0L-2 0', 'M-4 -6Q-4 0 0 0T4 6M4 -6L2 -3M-4 6L-2 3')
def script(p, spots, k=1.0):
    g = ''.join(f'<path transform="translate({x} {y}) scale({k})" d="{WORDS[i % 8]}" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>' for i, x, y in spots); m = p.mask(g); p.emit(m, '#c8f0ff', 1, bloom=5)
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), PEARL, bevel=7, depth=.8, grain=.05, graincell=24, wear=.4, spec=.45, gloss=28, bounce=.14)
    a = f(rect(x0, M - 7.5, x1, M + 7.5)); p.metal(a, WARD, bevel=3, depth=.5, grain=.05, graincell=20, spec=.2, sh=SOFT, tint=lambda s, col, L, d: ramp(L*.42, WARD)); p.recess(a, .5, 1.5)
    xs = [x for x in range(-120, 720, 16) if x0 + 8 < x < x1 - 4 and not (corner and x < 176)]; sp = [((x//16)*5 % 8, x, M) for x in xs if (x//16) % 8 not in (0, 7)]; script(p, (sp + [(i, M, x) for i, x, _ in sp]) if corner else ([(i, M, x) for i, x, _ in sp] if vertical else sp), .78)
    if not corner:
        for c in range(0, 720, 128):
            if x0 < c - 8 < x1: p.metal(f(poly(ngon((c - 4, M), 11, 6))), SILVER, bevel=4, grain=.05, wear=.9, spec=.6); p.metal(f(circ((c - 4, M), 5.6)), PEARL, bevel=5.6, grain=0, spec=1.0, gloss=50, outline=1)
    lips(p, f, x0, x1, SILVER, w=6, spec=.5)
def arc(c, r, a0, a1, w, end=.35):
    a = np.radians(np.linspace(a0, a1, 60)); return poly(limb(np.stack([c[0] + r*np.cos(a), c[1] + r*np.sin(a)], 1), lambda t: w*(end + (1 - end)*math.sin(math.pi*t)**.6)))
def energy(p, m, c, r, k=.5):
    """Ward-light: clear in the middle, bright toward its skin, with a faint honeycomb."""
    X, Y = p.grid(); u, v = (X - c[0])/r, (Y - c[1])/r; q = np.hypot(u, v); s3 = math.sqrt(3); z = 5.2; hx = np.abs(np.sin(X/z*math.pi/s3*1.0)) ; hx = np.minimum(np.minimum(np.abs(np.sin(X*math.pi/z/1.5)), np.abs(np.sin((X*.5 + Y*s3/2)*math.pi/z/1.5))), np.abs(np.sin((X*.5 - Y*s3/2)*math.pi/z/1.5)))
    al = np.clip(.20 + .75*np.clip(q, 0, 1)**4 + .22*np.clip(1 - hx/.22, 0, 1)*np.clip(q + .15, 0, 1), 0, .95)*k; p.over(ramp(.42 + .5*np.clip(q, 0, 1)**3 - .12*v, WARD), al*m); p.emit(m*np.clip(q, 0, 1)**4*.55*k, G, .6, bloom=5, add=False)
def dome(p, x, r, f=both, y=A):
    c = (x, y); m = p.mask(f(f'<path d="M{x-r} {y+5} L{x-r} {y} A{r} {r} 0 0 1 {x+r} {y} L{x+r} {y+5}Z"/>')); X, Y = p.grid()
    if f is both: energy(p, m*(X > Y), c, r, .85); energy(p, m*(X <= Y), (y, x), r, .85)
    else:
        for cx in {x, (p.w - x)}: energy(p, m*(np.abs(X - cx) < r + 1), (cx, y), r, .85)
    p.metal(f(arc(c, r, -180, 0, 2.5, .9)), SILVER, bevel=2.5, grain=.04, wear=.9, spec=.65, outline=1); p.metal(f(circ((x, y - r), 3.4)), PEARL, bevel=3.4, grain=0, spec=1, gloss=50, outline=1)
def rune(p, c, R):
    """A four-pointed star of light held in a small ring."""
    g = nova(c, 4, R*.11, R*.74) + nova(c, 4, R*.10, R*.40, -math.pi/4); m = p.mask(g); p.emit(m, '#ffffff', 1, bloom=R*.22); r = p.mask(f'<circle cx="{c[0]}" cy="{c[1]}" r="{R*.46}" fill="none" stroke="#fff" stroke-width="{max(1.1, R*.045)}"/>'); p.emit(r, '#d4f2ff', .9, bloom=R*.10)
def ward(p, c, R):
    X, Y = p.grid(); u, v = (X - c[0])/R, (Y - c[1])/R; r = np.hypot(u, v); m = np.clip((1 - r)*R*SS, 0, 1); p.shadow(m, dx=1, dy=2, soft=2, amt=.7); p.glow *= (1 - .9*m)[..., None]; z = np.sqrt(np.clip(1 - r*r, 0, 1)); p.over(ramp(.06 + .30*(1 - z) + .22*np.clip(v, 0, 1), WARD), m*.97); energy(p, m, c, R, .9); rune(p, c, R)
    hl = np.exp(-(((u + .42)/.20)**2 + ((v + .52)/.10)**2)); p.over(np.ones(3, np.float32), hl*m*.85)
BR = lambda e: [(88, A-5-e), (126, A-5-e), (140, A-2-e), (152, M-8-e*.7), (170+e*1.5, M), (152, M+8+e*.7), (140, B+2+e), (126, B+5+e), (88, B+5+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for x, r in ((220, 15), (190, 22), (153, 30)): dome(p, x, r)
    X, Y = p.grid(); q = np.hypot(X - 88, Y - 88); th = np.degrees(np.arctan2(Y - 88, X - 88)); sec = np.clip((62 - np.abs((th + 135 + 180) % 360 - 180))*.5, 0, 1); energy(p, np.clip((79 - q)*SS, 0, 1)*sec*p.mask(rect(-40, -40, 300, 300)), c, 79, .8)
    for r, w, s in ((78, 3.4, 62), (62, 2.6, 56), (49, 2.2, 50)): p.metal(arc(c, r, -135 - s, -135 + s, w, .5), SILVER, bevel=w, grain=.04, wear=.9, spec=.65, outline=1.1)
    for a in (-135, -98, -172): t = at(*c, a); p.metal(poly([t(36, -2.2), t(78, -1.6), t(78, 1.6), t(36, 2.2)]), SILVER, bevel=2, grain=.03, spec=.6, outline=1)
    for a, s in ((-135, 1.35), (-98, 1), (-172, 1)): t = at(*c, a); p.metal(poly([t(70, 0), t(79, -5*s), t(79 + 15*s, 0), t(79, 5*s)]), GILT, bevel=5, profile='ridge', grain=.03, wear=.9, spec=.6); p.metal(circ(t(77), 4.3*s), PEARL, bevel=4.3*s, grain=0, spec=1, gloss=50, outline=1)
    rails(p, 70, 330, corner=True); brace(p, BR, SILVER, PEARL); p.metal(both(circ((140, M), 5)), PEARL, bevel=5, grain=0, spec=1, gloss=50, outline=1.1)
    p.metal(circ(c, 37), SILVER, bevel=6, grain=.05, wear=1, spec=.6); p.metal(circ(c, 30.5), PEARL, bevel=5, grain=.04, spec=.5, sh=SOFT); p.metal(circ(c, 25), GILT, bevel=3.5, grain=.04, spec=.7); ward(p, c, 21.5); return p.finish()
SEAT = lambda W, y, x, d=24: (lambda e: [(W/2, y-14-e), (x-120, y-13-e), (x-88, y-12-e), (x-70, y-16-e), (x-52, y-8-e), (x-30, y-6-e), (x+e*1.7, y), (x-30, y+6+e), (x-52, y+8+e), (x-70, y+16+e), (x-88, y+12+e), (x-120, y+15+e), (W/2, y+d+e)])
def ellip(c, a, b, tilt, half, w):
    t = np.linspace(0, math.pi, 90) + (0 if half > 0 else math.pi); k = math.radians(tilt); x, y = a*np.cos(t), b*np.sin(t); return poly(limb(np.stack([c[0] + x*math.cos(k) - y*math.sin(k), c[1] + x*math.sin(k) + y*math.cos(k)], 1), lambda u: w*(.62 + .38*math.sin(math.pi*u) if half > 0 else .55)))
def top():
    W, H = 512, 256; c = (256, 116); o = (256, 170); p = P_(W, H, 31); Y = 176; S = lambda g: sym(g, W)
    for d, r in ((180, 17), (150, 27)): dome(p, 256 + d, r, S, Y - 8)
    X, Yy = p.grid(); q = np.hypot(X - o[0], Yy - o[1]); up = np.clip((o[1] - Yy)*.5, 0, 1); energy(p, np.clip((122 - q)*SS, 0, 1)*up, o, 122, .8)
    for r, w in ((121, 4.2), (103, 2.8), (86, 2.2)): p.metal(arc(o, r, -180, 0, w, .8), SILVER, bevel=w, grain=.04, wear=.9, spec=.65, outline=1.1)
    for a, k in ((-90, 1.5), (-58, 1.1), (-122, 1.1), (-26, .95), (-154, .95)):
        t = at(*o, a); p.metal(poly([t(50, -2.4), t(121, -1.7), t(121, 1.7), t(50, 2.4)]), SILVER, bevel=2, grain=.03, spec=.6, outline=1); p.metal(poly([t(112, 0), t(123, -6*k), t(123 + 15*k, 0), t(123, 6*k)]), GILT, bevel=6, profile='ridge', grain=.03, wear=.9, spec=.6); p.metal(circ(t(121), 5*k), PEARL, bevel=5*k, grain=0, spec=1, gloss=50, outline=1.1)
    saddle(p, W, SEAT(W, Y, 452), SILVER, PEARL)
    for s in (1, -1):
        for d in (104, 126, 148): p.metal(circ((256 + s*d, Y), 4.6), PEARL, bevel=4.6, grain=0, spec=1, gloss=50, outline=1.1)
    p.metal(circ(c, 56), SILVER, bevel=6, grain=.05, wear=1, spec=.6); p.metal(circ(c, 49.5), GILT, bevel=3, grain=.04, spec=.6, sh=SOFT); ward(p, c, 46.5); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46; c = (160, y)
    X, Y = p.grid(); q = np.hypot(X - 160, Y - y); energy(p, np.clip((70 - q)*SS, 0, 1)*np.clip((Y - y)*.5, 0, 1), c, 70, .8)
    for r, w in ((69, 3.2), (52, 2.4)): p.metal(arc(c, r, 12, 168, w, .5), SILVER, bevel=w, grain=.04, wear=.9, spec=.65, outline=1.1)
    for a in (90, 50, 130): p.metal(circ(at(*c, a)(69), 4.8), PEARL, bevel=4.8, grain=0, spec=1, gloss=50, outline=1.1)
    saddle(p, W, SEAT(W, y, 276, 16), SILVER, PEARL); p.metal(S_(circ((222, y), 4.8), W), PEARL, bevel=4.8, grain=0, spec=1, gloss=50, outline=1.1); p.metal(circ(c, 31), SILVER, bevel=5.5, grain=.05, wear=1, spec=.6); p.metal(circ(c, 24.5), GILT, bevel=3.5, grain=.04, spec=.7); ward(p, c, 21); return p.finish()
S_ = sym
def edge_h(): return edge_piece(rails, False, seed=71, bounce='#8fd0ff')
def edge_v(): return edge_piece(rails, True, seed=72, bounce='#8fd0ff')
