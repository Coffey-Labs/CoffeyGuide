# Warlock (Destruction): the same chain glowing over hellfire, scorched brass broken to points, and an infernal mid-fall.
from kit import *; from warlock import fel
BRASS = [(0, '#0e0502'), (.24, '#38190a'), (.46, '#6f3e18'), (.64, '#a66c2c'), (.82, '#deaa5c'), (1, '#ffedc0')]
CHAR = [(0, '#040303'), (.3, '#141011'), (.55, '#2b2224'), (.75, '#4d3e40'), (.92, '#88706c'), (1, '#dcc4b8')]
ROCK = [(0, '#060405'), (.24, '#211a1c'), (.46, '#443839'), (.64, '#6e5d5a'), (.82, '#a8948a'), (1, '#f0e0d0')]
CHAIN = [(0, '#080403'), (.24, '#2a170e'), (.46, '#573418'), (.64, '#8a5a2a'), (.82, '#c89a5a'), (1, '#ffeecb')]
FD = [(0, '#1c0300'), (.3, '#5c1402'), (.52, '#a23406'), (.72, '#e0640e'), (.9, '#ffa63a'), (1, '#ffe0a0')]; FH = [(0, '#5a1200'), (.28, '#c24404'), (.5, '#f8881a'), (.7, '#ffc04c'), (.88, '#ffe8a0'), (1, '#ffffff')]
FV = [(0, '#6a1000'), (.4, '#e85008'), (.72, '#ffa62c'), (1, '#fff4c4')]; GEM = [(0, '#062a02'), (.25, '#1c6c08'), (.45, '#54cc18'), (.62, '#a6fc44'), (.8, '#e6ffac'), (1, '#ffffff')]; G = '#ff7a20'; GG = '#7cf030'
P_ = lambda w, h, s: piece(w, h, s, '#ff7420', (.84, .97, 1.0)); K = variant('warlock', IRON=CHAR, PEWT=BRASS, CHAIN=CHAIN, FV=FV, G=G)
def rails(p, x0, x1, vertical=False, corner=False):
    K.rails(p, x0, x1, vertical, corner); f = both if corner else (swap if vertical else (lambda v: v)); rng = np.random.default_rng(4); g = ''
    for c in range(-128, 768, 128):
        for o, w, h in ((8, 9, 9), (21, 7, 14), (33, 8, 8)):
            if x0 < c + o < x1 and not (corner and c + o < 200): g += poly([(c + o - w, A + 2), (c + o - w*.2, A - h), (c + o + w, A + 2)])
    if g: p.metal(f(g), BRASS, bevel=6, profile='ridge', depth=1.1, grain=.12, wear=1, spec=.45)
def rock(p, pts, c, k, seed, glow=.0, a=0):
    t = math.radians(a); P = [(c[0] + (x*math.cos(t) - y*math.sin(t))*k, c[1] + (x*math.sin(t) + y*math.cos(t))*k) for x, y in pts]; p.seed += seed; p.metal(poly(P), ROCK, bevel=11*k, profile='ridge', depth=.9, grain=.34, graincell=10, wear=1, spec=.3, gloss=18, outline=1.6, bounce=.45)
def cracks(p, lines, w=2.4, bloom=6): m = p.mask(''.join(poly(limb(l, lambda t: w*(.35 + .65*math.sin(math.pi*min(1, t + .12))))) for l in lines)); n = fbm(m.shape, 6*SS, 2, 3); p.emit(m, ramp(.55 + .4*n, FV), 1, bloom=bloom)
def infernal(p, c, k):
    """A head of scorched rock: one heavy skull of stone, split by fire, with burning eyes and a furnace mouth."""
    T = lambda pts, s=1: [(c[0] + s*x*k, c[1] + y*k) for x, y in pts]; st = dict(profile='ridge', depth=.9, grain=.32, wear=1, spec=.3, gloss=18, outline=1.7, bounce=.40)
    def slab(pts, bevel, two=True, tone=1.0):
        for s in ((1, -1) if two else (1,)): p.seed += 1; p.metal(poly(T(pts, s)), ROCK, bevel=bevel*k, graincell=10, tint=lambda q, col, L, d: ramp(L*tone, ROCK), **st)
    for pts in ([(34, -50), (52, -84), (60, -44)], [(56, -38), (84, -58), (70, -14)], [(60, 4), (82, 8), (60, 30)]): slab(pts, 8)                                  # crest of spikes
    half = [(0, -64), (22, -62), (46, -48), (62, -24), (64, 8), (56, 34), (40, 54), (22, 66), (0, 68)]; p.seed += 1; p.metal(poly(T(half) + T(half[::-1][1:-1], -1)), ROCK, bevel=22*k, graincell=12, tint=lambda q, col, L, d: ramp(L*.62, ROCK), **{**st, 'profile': 'round', 'depth': .6})
    cracks(p, [jag(*T([(x0, y0)], s)[0], *T([(x1, y1)], s)[0], n, 4*k, i + (s > 0)*7) for s in (1, -1) for i, (x0, y0, x1, y1, n) in enumerate(((54, 10, 40, 48, 5), (58, -22, 50, 8, 4), (12, 56, 30, 60, 3)))] + [jag(*T([(2, -62)])[0], *T([(-1, -26)])[0], 5, 5*k, 2)], 3.0*k, 6*k)
    eye = ''.join(poly(T([(8, -8), (44, -20), (42, 2), (30, 10), (14, 6)], s)) for s in (1, -1)); p.over(rgb('#0a0403'), p.mask(eye)); glowshape(p, ''.join(poly(T([(13, -5), (40, -14), (37, 0), (28, 6), (17, 3)], s)) for s in (1, -1)), FV, G, bloom=13*k, hot=1.5, k=1)
    slab([(4, -20), (20, -18), (52, -36), (58, -22), (44, -14), (16, -2), (4, -4)], 8, tone=1.05); slab([(34, 14), (58, 2), (54, 28), (38, 40), (28, 28)], 9); p.seed += 1; p.metal(poly(T([(-7, -14), (7, -14), (12, 16), (0, 24), (-12, 16)])), ROCK, bevel=10*k, graincell=9, **st)
    mouth = poly(T([(-28, 32), (-14, 28), (0, 31), (14, 28), (28, 32), (22, 50), (0, 54), (-22, 50)])); p.over(rgb('#0a0403'), blur(p.mask(mouth), .6*SS)); glowshape(p, poly(T([(-24, 35), (0, 34), (24, 35), (19, 47), (0, 50), (-19, 47)])), FV, G, bloom=9*k, hot=1.8, k=1)
    p.metal(''.join(poly(T([(x - 5, 29), (x + 5, 29), (x, 42)])) for x in (-18, -6, 6, 18)) + ''.join(poly(T([(x - 4.5, 53), (x + 4.5, 53), (x, 43)])) for x in (-12, 0, 12)), ROCK, bevel=4*k, grain=.1, spec=.35, outline=1.2)
SH = [(0, -11), (20, -13), (46, -8), (62, 0), (44, 9), (18, 12), (0, 10)]
BR = lambda e: [(88, A-5-e), (118, A-5-e), (126, A-15-e), (134, A-6-e), (150, A-10-e), (144, M-6), (176+e*1.5, M), (144, M+6), (150, B+10+e), (134, B+6+e), (126, B+15+e), (118, B+5+e), (88, B+5+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88); Y = A + 2
    fel(p, [(112, Y, 58, 24, 13), (140, Y, 46, 25, 12), (166, Y, 33, 22, 10), (190, Y, 21, 18, 8)], FD, A, 62, both, '', 10); fel(p, [(106, Y, 38, 17, 10), (130, Y, 30, 19, 9), (154, Y, 21, 17, 7)], FH, A, 50, both, '', 8)
    for a, k, s in ((-135, 1.02, 1), (-106, .78, 2), (-164, .78, 3), (-82, .56, 4), (-188, .56, 5)): rock(p, SH, at(*c, a)(30), 1.24*k, s, a=a)
    cracks(p, [jag(*at(*c, a)(38), *at(*c, a + 3)(38 + L), 5, 3, i) for i, (a, L) in enumerate(((-135, 50), (-107, 34), (-163, 34)))], 2.4, 6)
    rails(p, 70, 330, corner=True); brace(p, BR, BRASS, None); p.gem(ngon((138, M), 7, 4), GEM, glow=GG, seed=3); p.gem(ngon((M, 138), 7, 4), GEM, glow=GG, seed=3); p.metal(star(c, 8, 28, 50, .2, math.pi/8), BRASS, bevel=5, profile='ridge', grain=.1, wear=1, spec=.5); round_boss(p, c, 37, BRASS, CHAR, BRASS); p.gem(ngon(c, 17, 8, .39), GEM, glow=GG, seed=5); return p.finish()
def top():
    W, H = 512, 256; c = (256, 124); p = P_(W, H, 31); Y = 176; S = lambda g: sym(g, W)
    fel(p, [(262, Y, 170, 12, 22), (290, Y, 156, 20, 21), (318, Y, 126, 30, 19), (346, Y, 94, 34, 16), (374, Y, 64, 34, 14), (402, Y, 36, 28, 11)], FD, Y, 150, S, '', 12); fel(p, [(272, Y, 138, 14, 17), (302, Y, 108, 22, 15), (330, Y, 78, 27, 13), (357, Y, 54, 27, 11), (382, Y, 32, 23, 9)], FH, Y, 124, S, '', 10)
    for s in (1, -1): rock(p, SH, (256 + s*92, 168), 1.0, 3, a=-90 + s*36); rock(p, SH, (256 + s*128, 172), .74, 5, a=-90 + s*48)
    saddle(p, W, K.SEAT(W, Y, 452), BRASS, CHAR)
    for s in (1, -1):
        for d in (100, 134): p.gem(ngon((256 + s*d, Y), 7, 4), GEM, glow=GG, seed=d)
    infernal(p, c, .96); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for a, k in ((90, .96), (58, .74), (122, .74), (34, .58), (146, .58)): rock(p, SH, at(160, y, a)(20), .98*k, int(k*9), a=a)
    cracks(p, [jag(160, y + 30, 161, y + 62, 4, 3, 2)], 2.2, 5); saddle(p, W, K.SEAT(W, y, 276, 17), BRASS, CHAR); p.gem(ngon((218, y), 7, 4), GEM, glow=GG, seed=3); p.gem(ngon((102, y), 7, 4), GEM, glow=GG, seed=3); round_boss(p, (160, y), 31, BRASS, CHAR, BRASS); p.gem(ngon((160, y), 14.5, 8, .39), GEM, glow=GG, seed=8); return p.finish()
edge_h, edge_v = edges(rails, '#ff7420')
