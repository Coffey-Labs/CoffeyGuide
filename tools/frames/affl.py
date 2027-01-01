# Warlock (Affliction): the chains rot into thorned vines, and the skull wears a crown of them and weeps.
from kit import *
VINE = [(0, '#07030a'), (.24, '#210c2c'), (.46, '#431d58'), (.64, '#6b3a88'), (.82, '#a674c4'), (1, '#ecc8fa')]
IRON = [(0, '#050504'), (.3, '#15170f'), (.55, '#2c301f'), (.75, '#4f5539'), (.92, '#8b9269'), (1, '#dfe4bc')]
PEWT = [(0, '#080905'), (.24, '#2a2e1b'), (.46, '#575d3a'), (.64, '#8a9160'), (.82, '#c4ca9a'), (1, '#fbfde4')]
BONE = [(0, '#14120a'), (.24, '#4c4a2c'), (.46, '#8a8658'), (.64, '#beb888'), (.82, '#e8e4bc'), (1, '#ffffff')]
GEM = [(0, '#22063a'), (.25, '#561488'), (.45, '#9440d4'), (.62, '#c888f8'), (.8, '#ecd0ff'), (1, '#ffffff')]; ROT = [(0, '#1a3400'), (.4, '#6ca410'), (.72, '#c0ee4a'), (1, '#f8ffcc')]; G = '#a8e83c'; GV = '#b060ff'
P_ = lambda w, h, s: piece(w, h, s, '#a0d030', (.94, .88, 1.0)); K = variant('warlock', IRON=IRON, PEWT=PEWT, BONE=BONE, FV=ROT, G=G)
def thorny(p, sp, w0, step=17, L=12, f=lambda g: g, seed=0, taper=.55, **k):
    """A vine with thorns on alternate sides."""
    s = np.asarray(sp, float); wd = (lambda t: w0*(1 - t)**taper + .6) if taper else (lambda t: w0); dr = np.gradient(s, axis=0); ds = np.linalg.norm(dr, axis=1); dr /= ds[:, None] + 1e-9; n = np.stack([-dr[:, 1], dr[:, 0]], 1); u = np.r_[0, np.cumsum(ds[1:])]; g = poly(limb(s, wd))
    for j, v in enumerate(np.arange(step*.6, u[-1] - 4, step)):
        i = int(np.searchsorted(u, v)); q, r, e = s[i], wd(i/(len(s) - 1)), 1 if j % 2 else -1; l = L*(.55 + .45*r/w0); g += poly([q + dr[i]*-l*.34 + n[i]*e*r*.5, q + n[i]*e*(r + l) + dr[i]*l*.45, q + dr[i]*l*.30 + n[i]*e*r*.5])
    p.metal(f(g), VINE, **{**dict(bevel=w0*.95, grain=.10, graincell=7, wear=1, spec=.35, gloss=20, outline=1.5), **k})
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), IRON, bevel=5, grain=.24, graincell=13, wear=.9, spec=.35); p.recess(f(rect(x0, A + 6, x1, B - 6)), .7, 2); seam(p, x0, vertical, corner, 377, ROT, .8, 14, 1.0, 2.6, 4); lips(p, f, x0, x1, PEWT, w=6, spec=.4, grain=.14)
    x = np.arange(x0, x1 + 1, 4.0); s0 = p.seed
    for ph in (0, math.pi): thorny(p, np.stack([x, M + 9.5*np.sin(2*math.pi*x/128 + ph)], 1), 4.6, 25.6, 9, f, taper=0)
    X, Y = p.grid(); U = np.maximum(X, Y) if corner else (Y if vertical else X); s1, p.seed = p.seed, s0; thorny(p, np.stack([x, M + 9.5*np.sin(2*math.pi*x/128)], 1), 4.6, 25.6, 9, f, taper=0, shadow=False, clip=np.clip(.5 + 9*np.cos(2*math.pi*U/128), 0, 1)); p.seed = s1
def drip(p, x, y, L, w):
    m = p.mask(poly(limb([(x, y), (x + .6, y + L*.5), (x, y + L)], lambda t: w*(.55 + .25*t))) + circ((x, y + L), w*1.05)); p.emit(m, ramp(np.full(m.shape, .74, np.float32), ROT), .95, bloom=w*1.3)
BR = lambda e: [(88, A-5-e), (126, A-5-e), (150, A-13-e), (141, A+2), (152, M-6), (176+e*1.5, M), (152, M+6), (141, B-2), (150, B+13+e), (126, B+5+e), (88, B+5+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for x, L, w, k in ((186, 74, 6, 6.4), (146, 104, 7.5, 6.0)): thorny(p, coil(x, A + 4, -58, L, .6, k, 1.6), w, 16, 11); thorny(p, coil(A + 4, x, 148, L, -.6, -k, 1.6), w, 16, 11)
    for s in (1, -1): thorny(p, coil(*at(*c, -135 + s*40)(22), -135 + s*40, 96, -s*.9, -s*4.6, 1.6), 9, 17, 11); thorny(p, coil(*at(*c, -135)(22), -135 + s*8, 70, s*.3, s*3.0, 1.8), 7.5, 16, 10)
    rails(p, 70, 330, corner=True); brace(p, BR, PEWT, IRON); p.gem(ngon((138, M), 7, 4), GEM, glow=GV, seed=3); p.gem(ngon((M, 138), 7, 4), GEM, glow=GV, seed=3); round_boss(p, c, 37, PEWT, IRON, PEWT); p.gem(ngon(c, 17, 8, .39), GEM, glow=GV, seed=5); return p.finish()
def top():
    W, H = 512, 256; c = (256, 132); p = P_(W, H, 31); Y = 176
    for s in (1, -1):
        for x, L, w, a, k in ((156, 92, 7, 30, 6.4), (112, 138, 9, 32, 5.6), (62, 150, 10, 34, 4.4)): thorny(p, coil(256 + s*x, Y + 2, -90 + s*a, L, -s*.4, -s*k, 1.7), w, 18, 14)
    for a, L in ((-90, 66), (-112, 62), (-68, 62), (-134, 54), (-46, 54)): q = at(256, 92, a); thorny(p, np.array([q(u) for u in np.linspace(10, L + 14, 24)]), 7, 18, 10)
    saddle(p, W, K.SEAT(W, Y, 452), PEWT, IRON)
    for s in (1, -1):
        for d in (100, 134): p.gem(ngon((256 + s*d, Y), 7, 4), GEM, glow=GV, seed=d)
    K.skull(p, c, 1.0)
    for x, L, w in ((230, 50, 2.6), (224, 30, 2.0), (237, 24, 1.7), (283, 62, 2.6), (289, 34, 2.0), (276, 22, 1.7)): drip(p, x, c[1] + 13, L, w)
    t = np.linspace(0, 1, 60); band = lambda y0, dy, ph: np.stack([256 + 62*np.cos(math.pi*(1 - t)), y0 + dy*np.sin(math.pi*t) + 5*np.sin(t*math.pi*5 + ph)], 1)       # the crown, twined across the brow
    thorny(p, band(90, -3, 0), 5.4, 15, 12, taper=0); thorny(p, band(92, 2, math.pi), 5.4, 15, 12, taper=0); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): thorny(p, coil(160 + s*56, y + 2, 90 - s*30, 74, s*.5, s*6.0, 1.6), 6, 15, 10); thorny(p, coil(160 + s*24, y + 4, 90 - s*24, 86, s*.6, s*4.4, 1.6), 7, 16, 11)
    saddle(p, W, K.SEAT(W, y, 276, 17), PEWT, IRON); p.gem(ngon((218, y), 7, 4), GEM, glow=GV, seed=3); p.gem(ngon((102, y), 7, 4), GEM, glow=GV, seed=3); round_boss(p, (160, y), 31, PEWT, IRON, PEWT); p.gem(ngon((160, y), 14.5, 8, .39), GEM, glow=GV, seed=8); return p.finish()
edge_h, edge_v = edges(rails, '#a0d030')
