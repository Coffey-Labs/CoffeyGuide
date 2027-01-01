# Shared parts: brackets, blades, feathers, leaves, horns, lightning, chains. All original shapes.
from frame import *
M = (A + B) / 2
SOFT = dict(amt=.5, soft=1.5, dx=1, dy=1.5)
def rot(g, a, c): return f'<g transform="rotate({a} {c[0]} {c[1]})">{g}</g>'
def piece(w, h, seed, bounce, cool): p = Piece(w, h, seed=seed, bounce=bounce); p.cool = cool; return p
def at(x, y, a):
    """Local (along, across) -> canvas, for something at (x, y) pointing a degrees."""
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); return lambda u, v=0.0: (x + u*c - v*s, y + u*s + v*c)
def brace(p, pts, outer, inner, e=-6.5, ko={}, ki={}):
    """The bracket that carries a boss down both rails. pts(e) gives its outline grown by e."""
    p.metal(both(poly(pts(0))), outer, **{**dict(bevel=6, grain=.1, wear=.9, gloss=34, spec=.45), **ko})
    if inner: p.metal(both(poly(pts(e))), inner, **{**dict(bevel=5, grain=.2, graincell=13, wear=.9, sh=SOFT), **ki})
def saddle(p, W, pts, outer, inner, e=(4, -3.5), ko={}, ki={}):
    """The bracket under a crest or keystone: right half given by pts(e), mirrored."""
    p.metal(sym(poly(pts(e[0])), W), outer, **{**dict(bevel=6, grain=.1, wear=.9, gloss=34, spec=.45), **ko})
    if inner: p.metal(sym(poly(pts(e[1])), W), inner, **{**dict(bevel=6, grain=.2, graincell=13, wear=.9, sh=SOFT), **ki})
def studs(p, cs, r, stops, **k): p.metal(''.join(circ(c, r) for c in cs), stops, **{**dict(bevel=r, grain=.03, spec=.8, outline=1, sh=dict(amt=.6, soft=1, dx=.5, dy=1)), **k})
def round_boss(p, c, R, rim, face, hub, rivets=8, kf={}):
    p.metal(circ(c, R), rim, bevel=6, grain=.1, wear=1, gloss=34, spec=.5); p.metal(circ(c, R*.81), face, **{**dict(bevel=6, grain=.2, graincell=12, wear=.9, profile='step', sh=SOFT), **kf})
    if rivets: studs(p, ngon(c, R*.9, rivets, math.pi/rivets), R*.06, face)
    if hub: p.metal(circ(c, R*.58), hub, bevel=4, grain=.07, wear=.9, spec=.65)
def blade(p, x, y, a, L, w, stops, tip=None, reach=.4, fuller=True, shape=None):
    """A double-edged blade; tip = ramp that stains its point (venom, blood)."""
    q = at(x, y, a); o = shape or [(0, .66), (.22, .92), (.40, 1.0), (.62, .84), (.82, .50), (1, 0)]
    pts = [q(u*L, v*w) for u, v in o] + [q(u*L, -v*w) for u, v in o[::-1][1:]]; ux, uy = math.cos(math.radians(a)), math.sin(math.radians(a))
    def stain(s, col, Lv, d):
        X, Y = s.grid(); t = ((X - x)*ux + (Y - y)*uy) / L; n = fbm(X.shape, 7*SS, 3, int(L*7 + w)); k = (smooth((t - (1 - reach) + (n - .5) * .42) / .22) * .95)[..., None]; return col * (1 - k) + ramp(Lv * .95, tip) * k
    m, d = p.metal(poly(pts), stops, bevel=w*1.05, profile='ridge', depth=1.1, grain=.07, wear=.9, spec=.55, gloss=30, outline=1.3, tint=stain if tip else None)
    if fuller: p.recess(poly([q(.05*L, .14*w), q(.60*L, .10*w), q(.66*L, 0), q(.60*L, -.10*w), q(.05*L, -.14*w)]), .6, .8)
    return m
def axe(p, x, y, a, k, stops, edge=None):
    """A crescent axe blade; its edge can be bloodied."""
    g = f'<g transform="translate({x} {y}) rotate({a}) scale({k})"><path d="M12 -9 C34 -9 47 -19 55 -46 C78 -26 88 -10 88 0 C88 10 78 26 55 46 C47 19 34 9 12 9Z"/></g>'
    def t(s, col, Lv, d):
        X, Y = s.grid(); n = fbm(X.shape, 8*SS, 3, 41); r = np.hypot(X - x, Y - y) / k; f = np.clip((d / (7*k))[..., None], 0, 1); base = ramp(Lv * .78, stops) * f + ramp(Lv * 1.12 + .10, stops) * (1 - f)   # ground edge, darker cheek
        if not edge: return base
        q = (smooth((r - 79 + (n - .5) * 40) / 9) * .88)[..., None]; return base * (1 - q) + ramp(Lv, edge) * q
    return p.metal(g, stops, bevel=13*k, profile='ridge', depth=.9, grain=.06, graincell=14, wear=1, spec=.5, gloss=30, outline=1.5, tint=t)
def feather(p, x, y, a, L, w, stops, band=None, seed=0):
    q = at(x, y, a); ux, uy = math.cos(math.radians(a)), math.sin(math.radians(a)); rng = np.random.default_rng(seed)
    sp = np.array([q(u*L, 3*math.sin(u*2.6) * w / 9) for u in np.linspace(0, 1, 36)]); m = p.mask(poly(limb(sp, lambda t: w * (math.sin(math.pi * min(1, t*.86 + .10)) ** .55) + .2)))
    for i in range(3):   # splits in the vane
        u = rng.uniform(.3, .85); s = rng.choice([-1, 1]); m = m * (1 - p.mask(poly([q(u*L, s*w*.15), q((u + .17)*L, s*w*1.5), q((u + .12)*L, s*w*1.6)])))
    def t(s, col, Lv, d):
        X, Y = s.grid(); u = ((X - x)*ux + (Y - y)*uy) / L; v = ((X - x)*-uy + (Y - y)*ux); bar = np.sin((u*L - np.abs(v) * 1.1) * 2.3); c = ramp(np.clip(Lv + bar * .075 + .05, 0, 1), stops)
        if band:
            for lo, hi, st in band: k = (smooth((u - lo) / .05) * smooth((hi - u) / .05))[..., None]; c = c * (1 - k) + ramp(np.clip(Lv + bar * .075, 0, 1), st) * k
        return c
    p.metal(m, stops, bevel=w*.9, profile='round', depth=.5, grain=.05, wear=.4, spec=.15, outline=1.3, tint=t, bounce=.12); p.metal(poly(limb(sp[:-3], lambda t: 1.15*(1-t) + .3)), [(0, '#3a2a1a'), (.5, '#c9b48c'), (1, '#fff8e4')], bevel=1, grain=0, outline=.5, shadow=False)
def leafy(p, x, y, a, L, w, stops, bend=.5, seed=0):
    """A broad leaf with a midrib and side veins."""
    sp = coil(x, y, a, L, bend, -bend, 1, 36); wd = lambda t: w * (math.sin(math.pi * min(1, t ** .75)) ** .85) * (1 - .18 * t) + .15; m, d = p.metal(poly(limb(sp, wd)), stops, bevel=w*.9, profile='round', depth=.55, grain=.08, graincell=7, wear=.5, spec=.35, gloss=18, outline=1.3, bounce=.12)
    dr = np.gradient(sp, axis=0); dr /= np.linalg.norm(dr, axis=1)[:, None]; n = np.stack([-dr[:, 1], dr[:, 0]], 1); g = '<path d="M' + 'L'.join(f'{i:.1f} {j:.1f}' for i, j in sp[:-2]) + f'" fill="none" stroke="#fff" stroke-width="{max(.9, w*.13):.2f}"/>'
    for i in range(5, 31, 5):
        for s in (1, -1): e = sp[i] + dr[i]*w*.55 + n[i]*s*wd(i/35)*.8; g += f'<path d="M{sp[i][0]:.1f} {sp[i][1]:.1f}L{e[0]:.1f} {e[1]:.1f}" stroke="#fff" stroke-width="{max(.6, w*.07):.2f}"/>'
    v = p.mask(g) * m; p.over(ramp(np.full(m.shape, .80, np.float32), stops), v * .6)
def horn(p, spine, w, stops, rings=14, pw=.85, bevel=None, **k):
    """A horn, ridged across its length."""
    s = np.asarray(spine); wd = lambda t: w * (1 - t) ** pw + .4; m, d = p.metal(poly(limb(s, wd)), stops, **{**dict(bevel=bevel or w, profile='round', depth=1.05, grain=.12, graincell=8, wear=.9, spec=.5, gloss=24, outline=1.5), **k})
    dr = np.gradient(s, axis=0); dr /= np.linalg.norm(dr, axis=1)[:, None] + 1e-9; n = np.stack([-dr[:, 1], dr[:, 0]], 1); g = h = ''; N = len(s)
    for j in range(1, rings):
        t = (j / rings) ** .9 * .8; i = int(t * (N - 1)); r = wd(t) * 1.05; f = lambda o: 'M{:.1f} {:.1f}Q{:.1f} {:.1f} {:.1f} {:.1f}'.format(*(s[i] + n[i]*r + dr[i]*o), *(s[i] + dr[i]*(o + r*.7)), *(s[i] - n[i]*r + dr[i]*o)); z = max(.7, w*.13*(1-t)); g += f'<path d="{f(0)}" fill="none" stroke="#fff" stroke-width="{z:.2f}"/>'; h += f'<path d="{f(z*1.1)}" fill="none" stroke="#fff" stroke-width="{z*.7:.2f}"/>'
    if rings: p.rgb *= (1 - p.mask(g) * m * .55)[..., None]; p.over(ramp(np.full(m.shape, .85, np.float32), stops), p.mask(h) * m * .28)
    return m
def jag(x0, y0, x1, y1, n, amp, seed):
    rng = np.random.default_rng(seed); t = np.linspace(0, 1, n + 1); d = np.array([x1 - x0, y1 - y0]); L = np.linalg.norm(d); nr = np.array([-d[1], d[0]]) / L
    o = np.r_[0, np.where(np.arange(n - 1) % 2, 1, -1) * rng.uniform(.35, 1, n - 1) * amp, 0]; t[1:-1] += rng.uniform(-.25, .25, n - 1) / n; return np.array([x0, y0]) + t[:, None]*d + o[:, None]*nr
def bolts(p, lines, w, outer, core='#ffffff', bloom=6, strength=1):
    """Forked lightning: a hot core inside a colored sheath."""
    def body(k): return ''.join(poly(limb(np.vstack([np.linspace(l[i], l[i+1], 7, endpoint=False) for i in range(len(l)-1)] + [l[-1:]]), lambda t: (w*ws*(1 - t)**.7 + .35)*k)) for l, ws in lines)
    p.emit(p.mask(body(1.0)), outer, .95*strength, bloom=bloom); p.emit(p.mask(body(.42)), core, 1, bloom=bloom*.35)

def nova(c, n, r0, r1, a0=-math.pi/2, alt=1.0):
    """A solid n-pointed star: points at r1 (every other one alt times as long), valleys at r0."""
    return poly([(c[0] + r*math.cos(a), c[1] + r*math.sin(a)) for i in range(n) for r, a in ((r1*(alt if i % 2 else 1), a0 + i*2*math.pi/n), (r0, a0 + (i + .5)*2*math.pi/n))])

def variant(name, **over):
    """A class's file loaded afresh with some of its colors or parts swapped: same family, different spec."""
    import importlib.util, os
    sp = importlib.util.spec_from_file_location(name + '_v', os.path.join(os.path.dirname(os.path.abspath(__file__)), name + '.py')); m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m); m.__dict__.update(over); return m
def edges(rails, bounce): return (lambda: edge_piece(rails, False, seed=71, bounce=bounce)), (lambda: edge_piece(rails, True, seed=72, bounce=bounce))
def arc(c, r, a0, a1, w, end=.35):
    a = np.radians(np.linspace(a0, a1, 60)); return poly(limb(np.stack([c[0] + r*np.cos(a), c[1] + r*np.sin(a)], 1), lambda t: w*(end + (1 - end)*math.sin(math.pi*t)**.6)))
def sabre(p, x, y, a, L, w, stops, bend=.6, edge=None, belly=1.25):
    """A curved blade that swells before its point; edge = ramp for the ground edge."""
    sp = coil(x, y, a, L, bend, bend, 1, 60); wd = lambda t: w*(.72 + (belly - .72)*min(1, t/.72)**1.6)*(1 if t < .66 else max(0, (1 - t)/.34)**.95) + .12
    def t(s, col, Lv, d): f = np.clip(d/(w*.42), 0, 1)[..., None]; return ramp(Lv*.84, stops)*f + ramp(Lv*1.08 + .07, edge or stops)*(1 - f)
    p.metal(poly(limb(sp, wd)), stops, bevel=w*1.05, profile='ridge', depth=1.0, grain=.06, wear=.9, spec=.55, gloss=30, outline=1.4, tint=t); p.recess(poly(limb(sp[3:36], lambda t: w*.13*(1 - t*.6))), .6, .8); return sp
def glowshape(p, g, stops, G, bloom=6, hot=1.5, k=.95):
    """A lit shape: deep color at the rim, white-hot in the middle."""
    m = p.mask(g); core = blur(m, hot*SS)*m; p.emit(m, ramp(np.clip(.06 + .74*core, 0, 1), stops), k, bloom=bloom)
def crescent(c, R, rot=0, open_=42, thick=.52):
    """A crescent moon, its horns pointing along rot."""
    o = math.radians(open_); tx, ty = R*math.cos(o), R*math.sin(o); ix = -R + 2*R*thick                                  # inner arc runs through the horns and (ix, 0)
    cx = (tx*tx + ty*ty - ix*ix) / (2*(tx - ix)); r = abs(cx - ix); th = math.atan2(ty, tx - cx); pts = [(R*math.cos(a), R*math.sin(a)) for a in np.linspace(o, 2*math.pi - o, 70)] + [(cx + r*math.cos(a), r*math.sin(a)) for a in np.linspace(2*math.pi - th, th, 60)]
    k, s = math.cos(math.radians(rot)), math.sin(math.radians(rot)); return poly([(c[0] + x*k - y*s, c[1] + x*s + y*k) for x, y in pts])
