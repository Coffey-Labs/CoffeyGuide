# Druid (Restoration): two living roots twined into a rail, leaves and antlers, and a tree lit from within.
from kit import *
BARK = [(0, '#0a0502'), (.24, '#2c190b'), (.46, '#573a1e'), (.64, '#87653c'), (.82, '#bf9f6c'), (1, '#efdcb4')]
LEAF = [(0, '#051205'), (.24, '#153c12'), (.46, '#33761f'), (.64, '#69ac34'), (.82, '#b2e065'), (1, '#f6ffd2')]
FRESH = [(0, '#0c1f04'), (.24, '#2f5f10'), (.46, '#69a524'), (.64, '#a7d943'), (.82, '#dcf88e'), (1, '#fdffe6')]
RUST = [(0, '#210802'), (.24, '#692307'), (.46, '#b4500f'), (.64, '#ea8a28'), (.82, '#ffc76c'), (1, '#fff2cc')]
BONE = [(0, '#1e1208'), (.24, '#604a2e'), (.46, '#a0845c'), (.64, '#d0b98e'), (.82, '#f2e5c6'), (1, '#ffffff')]
SEED = [(0, '#03240a'), (.25, '#0c6420'), (.45, '#2fbe3c'), (.62, '#86f06a'), (.8, '#dcffb4'), (1, '#ffffff')]
P_ = lambda w, h, s: piece(w, h, s, '#a6d84a', (.92, .88, 1.0)); G = '#8cf47a'
def strand(x0, x1, ph, w=8.2, amp=6.6, per=128, ya=0):
    x = np.arange(x0, x1 + 1, 4.0); return poly(limb(np.stack([x, M + ya + amp*np.sin(2*math.pi*x/per + ph)], 1), lambda t: w))
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); ax = 'xy' if corner else ('y' if vertical else 'x'); k = dict(bevel=8, grain=.16, graincell=7, wear=1, spec=.25, gloss=16, streak=(34, 3, 2.4, .42, ax), outline=1.8)
    p.metal(f(strand(x0, x1, math.pi/2, 3.2, 10, 64)), BARK, **{**k, 'bevel': 3.2}); s0 = p.seed; p.metal(f(strand(x0, x1, 0)), BARK, **k); p.metal(f(strand(x0, x1, math.pi)), BARK, **k)
    X, Y = p.grid(); U = np.maximum(X, Y) if corner else (Y if vertical else X)       # the first root passes back over at every other crossing
    s1, p.seed = p.seed, s0; p.metal(f(strand(x0, x1, 0)), BARK, **{**k, 'shadow': False, 'clip': np.clip(.5 + 9*np.cos(2*math.pi*U/128), 0, 1)}); p.seed = s1
    def tuft(i, x, s, big=1):
        y = M + s*9; rng = np.random.default_rng(i)
        for a, L in ((-42, 24), (-96, 20), (8, 19)):
            st = [LEAF, FRESH, LEAF, RUST][rng.integers(4)]; L *= big; aa = a*s + rng.uniform(-9, 9); q = (x, y, aa) if not vertical else (y, x, 90 - aa); leafy(p, *q, L, L*.27, st, .5)
    if not corner:
        for i, (x, s) in enumerate(((70, 1), (176, -1), (300, 1), (412, -1))):
            for o in (-512, 0, 512):
                if x0 < x + o < x1: tuft(i, x + o, s, .85)
        for x in (128, 384, 640):
            q = (x, M) if not vertical else (M, x); p.metal(circ(q, 5), FRESH, bevel=5, grain=.02, spec=.8); p.emit(p.mask(circ(q, 3.4)), G, .5, bloom=5)
def antler(p, sp, w, tines, f=lambda g: g):
    s = np.asarray(sp); g = poly(limb(s, lambda t: w*(1 - t)**.6 + .5))
    for t, da, L, tw, bend in tines:
        i = int(t*(len(s) - 1)); d = s[min(i + 1, len(s) - 1)] - s[i - 1]; a = math.degrees(math.atan2(d[1], d[0])) + da; g += poly(limb(coil(*s[i], a, L, bend, bend, 1, 30), lambda u: tw*(1 - u)**.75 + .3))
    p.metal(f(g), BONE, bevel=w, profile='round', depth=1.0, grain=.12, graincell=8, wear=1, spec=.35, gloss=18, outline=1.5, streak=(18, 2.4, 1.0, .25, 'xy'))
def knot(p, c, R, gem=True):
    rng = np.random.default_rng(int(R)); g = ''
    for i, (r, w) in enumerate(((R*.90, R*.14), (R*.74, R*.12))):
        a = np.linspace(0, 2*math.pi, 90); s = np.stack([c[0] + (r + R*.05*np.sin(a*5 + i*2.4))*np.cos(a), c[1] + (r + R*.05*np.sin(a*5 + i*2.4))*np.sin(a)], 1); g = poly(limb(s, lambda t: w)); p.metal(g, BARK, bevel=w, grain=.16, graincell=7, wear=1, spec=.25, streak=(14, 3, 1.6, .4, 'xy'), outline=1.6)
    if gem: p.metal(circ(c, R*.60), BONE, bevel=4, grain=.07, wear=1, spec=.5); p.gem(ngon(c, R*.47, 8, .39), SEED, glow=G, seed=5)
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    antler(p, chain(((92, 84), (112, 58), (110, 30), (134, 6))), 6.5, ((.35, 62, 34, 4, -.9), (.62, 58, 28, 3.4, -.9), (.5, -58, 24, 3.4, .8)), both)
    for i, (x, a, L) in enumerate(((212, -24, 30), (196, -62, 30), (180, -28, 38), (162, -70, 38), (148, -32, 46), (130, -62, 48))):
        st = (LEAF, FRESH, RUST, LEAF, FRESH, LEAF)[i]; leafy(p, x, A + 6, a, L, L*.25, st, .5); leafy(p, A + 6, x, 90 - a, L, L*.25, st, -.5)
    for a, L, st in ((-100, 64, LEAF), (-170, 64, LEAF), (-119, 78, FRESH), (-151, 78, FRESH), (-135, 96, LEAF)): leafy(p, *c, a, L, L*.21, st, .35 if a > -135 else -.35)
    leafy(p, 80, 80, -128, 60, 11, RUST, .4); leafy(p, 80, 80, -144, 56, 10, FRESH, -.4); rails(p, 84, 330, corner=True)
    p.metal(both(poly(limb(bez([(92, M - 3), (120, A - 3), (146, B + 5), (176, M)], 40), lambda t: 8*(1 - t)**.5 + .6))), BARK, bevel=7, grain=.16, graincell=7, wear=1, spec=.25, streak=(26, 3, 1.8, .4, 'xy'))
    for a, L, st in ((12, 40, LEAF), (-14, 34, FRESH)): leafy(p, 118, M + 4, a, L, L*.25, st, .4); leafy(p, M + 4, 118, 90 - a, L, L*.25, st, -.4)
    knot(p, c, 38); return p.finish()
def tree(p, c, R):
    """The tree in the crest: light running up the trunk into its crown."""
    p.metal(circ(c, R), BARK, bevel=5, grain=.1, spec=.1, sh=SOFT, tint=lambda s, col, L, d: ramp(L*.34, [(0, '#020602'), (1, '#1d4a22')]))
    g = poly(limb([(c[0], c[1] + R*.86), (c[0], c[1] + R*.3), (c[0], c[1] - R*.1)], lambda t: R*.13*(1 - t*.55)))
    for a, L, b, y in ((-150, .62, .9, .18), (-30, .62, -.9, .18), (-125, .72, -.5, .0), (-55, .72, .5, .0), (-90, .74, 0, -.05)): g += poly(limb(coil(c[0], c[1] + R*y, a, R*L, b, b, 1, 24), lambda t: R*.06*(1 - t*.7)))
    for s in (1, -1): g += poly(limb(coil(c[0], c[1] + R*.74, 90 - s*62, R*.56, -s*.5, -s*.5, 1, 20), lambda t: R*.07*(1 - t) + .3))
    m = p.mask(g) * p.mask(circ(c, R*.93)); p.emit(m, ramp(np.full(m.shape, .8, np.float32), SEED), .95, bloom=5); rng = np.random.default_rng(12)
    for i in range(46):
        a, r = rng.uniform(math.pi, 2*math.pi), R * .80 * rng.uniform(.25, 1)**.6; q = (c[0] + r*math.cos(a)*1.02, c[1] + r*math.sin(a)*.92 - R*.02); leafy(p, *q, rng.uniform(-170, -10), R*.24, R*.075, [FRESH, LEAF, FRESH, RUST][rng.integers(4)], .3)
def top():
    W, H = 512, 256; c = (256, 142); p = P_(W, H, 31); Y = 176; S = lambda g: sym(g, W)
    antler(p, chain(((284, 126), (322, 120), (350, 104), (352, 70)), ((352, 70), (353, 48), (346, 30), (330, 14))), 10, ((.20, -62, 46, 5.5, -.7), (.40, -58, 52, 5.5, -.8), (.50, 48, 50, 5.2, -.8), (.70, 52, 42, 4.4, -.9), (.80, -46, 30, 3.8, -.5)), S)
    for i, (x, a, L) in enumerate(((424, -14, 40), (404, -44, 40), (384, -18, 48), (362, -52, 50), (340, -22, 56), (318, -58, 56))):
        st = (LEAF, FRESH, LEAF, RUST, FRESH, LEAF)[i]
        for s in (1, -1): leafy(p, 256 + s*(x - 256), Y - 4, a if s > 0 else 180 - a, L, L*.25, st, .45*s)
    for ph, w in ((0, 9), (math.pi, 9)):
        x = np.arange(0, 197, 4.0); g = poly(limb(np.stack([256 + x, Y + 2 + 9*np.sin(x/196*math.pi*4 + ph)*(1 - x/230)], 1), lambda t: w*(1 - t)**.55 + .6)); p.metal(S(g), BARK, bevel=8, grain=.16, graincell=7, wear=1, spec=.25, streak=(34, 3, 2.2, .42, 'x'), outline=1.8)
    for x, a, L, st in ((330, 24, 34, LEAF), (372, 16, 30, FRESH), (404, 10, 24, LEAF)):
        for s in (1, -1): leafy(p, 256 + s*(x - 256), Y + 8, a if s > 0 else 180 - a, L, L*.25, st, .4*s)
    knot(p, c, 58, False); tree(p, c, 38); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46; S = lambda g: sym(g, W)
    for a, L, b in ((78, 78, .8), (56, 70, .9), (34, 62, 1.0)): p.metal(S(poly(limb(coil(166, y + 4, a, L, -b, b*2.4, 1.2, 40), lambda t: 6.5*(1 - t)**.8 + .4))), BARK, bevel=6, grain=.14, graincell=7, wear=1, spec=.25, streak=(20, 3, 1.6, .4, 'xy'))
    for ph in (0, math.pi): x = np.arange(0, 113, 4.0); p.metal(S(poly(limb(np.stack([160 + x, y + 8*np.sin(x/112*math.pi*2.5 + ph)*(1 - x/130)], 1), lambda t: 8*(1 - t)**.55 + .6))), BARK, bevel=7, grain=.16, graincell=7, wear=1, spec=.25, streak=(34, 3, 2.0, .42, 'x'))
    for x, a, L, st in ((232, -22, 30, LEAF), (214, 30, 32, FRESH), (200, -38, 30, FRESH), (194, 58, 34, LEAF)):
        for s in (1, -1): leafy(p, 160 + s*(x - 160), y, a if s > 0 else 180 - a, L, L*.26, st, .4*s)
    knot(p, (160, y), 30); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, bounce='#a6d84a')
def edge_v(): return edge_piece(rails, True, seed=72, bounce='#a6d84a')
