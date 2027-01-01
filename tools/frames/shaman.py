# Shaman (Elemental): storm-worn stone blocks cut with glowing marks, copper bands, ram's horns and lightning.
from kit import *
STONE = [(0, '#050709'), (.24, '#1a2129'), (.46, '#3b4652'), (.64, '#677684'), (.82, '#a3b3bf'), (1, '#eef6fa')]
COPPER = [(0, '#130602'), (.24, '#481e08'), (.46, '#8b471a'), (.64, '#c67a3a'), (.82, '#f1b878'), (1, '#fff0d6')]
HORN = [(0, '#0d0805'), (.24, '#3a281a'), (.46, '#70543a'), (.64, '#a5855f'), (.82, '#dcc299'), (1, '#fff5df')]
STORM = [(0, '#030f33'), (.25, '#0a3a99'), (.45, '#1a80ec'), (.62, '#5fc8ff'), (.8, '#c2f1ff'), (1, '#ffffff')]
P_ = lambda w, h, s: piece(w, h, s, '#3a9cff', (1.0, .96, .86)); G = '#4ab4ff'; BOLT = '#3f9dff'
GLYPH = ('M-7 -6L0 1L7 -6M0 1L0 8', 'M-7 6L-3 -6L3 6L7 -6', 'M0 -8L0 8M-6 -3L6 3', 'M-6 -6L6 -6L0 3ZM0 3L0 8', 'M-7 0L0 -7L7 0L0 7Z', 'M-6 7L-6 -5L6 5L6 -7', 'M-7 -5L7 -5M-7 1L7 1M0 1L0 8', 'M-6 -7L4 0L-6 7')
def glyphs(p, spots, k=1.0, glow=1):
    g = ''.join(f'<path transform="translate({x} {y}) scale({k})" d="{GLYPH[i % 8]}" fill="none" stroke="#fff" stroke-width="2.3" stroke-linejoin="round" stroke-linecap="round"/>' for i, x, y in spots)
    wide = g.replace('stroke-width="2.3"', 'stroke-width="4.4"'); p.rgb *= (1 - p.mask(wide) * .75)[..., None]; m = p.mask(g); p.emit(m, '#8fdcff', .95*glow, bloom=5)
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A + 1, x1, B - 1)), STONE, bevel=4, grain=.1, spec=.1, tint=lambda s, col, L, d: col * .35)
    bl = ''; xs = [x for x in range(-128, 768, 64) if x0 - 70 < x < x1]
    for i, x in enumerate(xs): a, b = max(x0, x + 1.6), min(x1, x + 62.4); bl += poly([(a + 2, A + 1), (b - 3, A), (b, A + 4), (b - 1, B - 3), (b - 4, B), (a + 3, B - 1), (a, B - 5), (a + 1, A + 5)]) if b - a > 12 else ''
    p.metal(f(bl), STONE, bevel=5.5, grain=.34, graincell=12, wear=1, spec=.3, gloss=18, outline=1.6)
    lips(p, f, x0, x1, COPPER, w=5, spec=.5, grain=.07)
    sp = [((x // 64) % 8, x + 32, M) for x in xs if x0 < x + 20 and x + 44 < x1 and not (corner and x + 32 < 200)]
    if corner: glyphs(p, sp + [(i, M, x) for i, x, _ in sp])
    else: glyphs(p, [(i, M, x) for i, x, _ in sp] if vertical else sp)
BR = lambda e: [(88, A-6-e), (132, A-6-e), (132, A-2-e), (148, A-2-e), (148, M-10-e*.8), (172+e*1.5, M), (148, M+10+e*.8), (148, B+2+e), (132, B+2+e), (132, B+6+e), (88, B+6+e)]
def orb(p, c, R):
    """A ball of storm: cloud bands and a fork of lightning inside glass."""
    X, Y = p.grid(); u, v = (X - c[0])/R, (Y - c[1])/R; r = np.hypot(u, v); m = np.clip((1 - r)*R*SS, 0, 1); p.shadow(m, dx=1, dy=2, soft=2, amt=.8); p.glow *= (1 - .9*m)[..., None]; z = np.sqrt(np.clip(1 - r*r, 0, 1)); th = np.arctan2(v, u) + r*3.2
    n = fbm(X.shape, 13*SS, 4, 21); sw = .5 + .5*np.sin(th*2 + n*5); T = .10 + .34*z*sw + .30*(n - .4) + .22*np.clip(v, 0, 1); p.over(ramp(T, STORM), m); g0 = p.a.copy()
    L = [(jag(c[0] - R*.35, c[1] - R*.75, c[0] + R*.22, c[1] + R*.72, 6, R*.22, 3), 1), (jag(c[0] + R*.02, c[1] - R*.12, c[0] + R*.68, c[1] + R*.18, 4, R*.15, 8), .7), (jag(c[0] - R*.06, c[1] + R*.12, c[0] - R*.58, c[1] + R*.45, 4, R*.14, 5), .7)]
    bolts(p, L, R*.075, '#7cd0ff', bloom=R*.14); p.rgb *= (1 - m*smooth((r - .8)/.2)*.7)[..., None]; hl = np.exp(-(((u + .40)/.20)**2 + ((v + .50)/.12)**2)); p.over(np.ones(3, np.float32), hl*m*.85)
def corner():
    p = P_(256, 256, 11); c = (88, 88); J = []
    for x0, y0, x1, y1, n, am, sd, w in ((98, 84, 46, 6, 7, 9, 5, 1.0), (98, 78, 142, 5, 6, 8, 6, .95), (134, 20, 176, 10, 4, 6, 9, .6), (150, 74, 238, 34, 7, 8, 12, .9)):
        J.append((jag(x0, y0, x1, y1, n, am, sd), w))
        J.append((jag(y0, x0, y1, x1, n, am, sd + 40), w))
    bolts(p, J, 5.6, BOLT, bloom=9)
    for x, h, w in ((206, 13, 12), (181, 22, 13), (154, 32, 14), (126, 42, 15)):       # standing stones
        g = poly([(x - w*.8, A + 4), (x - w*.9, A - h*.55), (x - w*.35, A - h), (x + w*.5, A - h*.93), (x + w*.9, A - h*.5), (x + w*.8, A + 4)]); p.metal(both(g), STONE, bevel=6, grain=.34, graincell=11, wear=1, spec=.3, gloss=18); p.metal(both(rect(x - w*.92, A - h*.32 - 2.4, x + w*.92, A - h*.32 + 2.4)), COPPER, bevel=2.4, grain=.05, spec=.6, outline=1)
    for a, r, h, w in ((-101, 84, 50, 12), (-169, 84, 50, 12), (-117, 84, 64, 13), (-153, 84, 64, 13), (-135, 84, 88, 17)):       # a ring of menhirs round the storm
        q = at(88, 88, a); p.metal(poly([q(20, -w*.8), q(h*.72, -w), q(h*.97, -w*.45), q(h, w*.3), q(h*.80, w*.95), q(20, w*.8)]), STONE, bevel=7, grain=.34, graincell=11, wear=1, spec=.3, gloss=18); p.metal(poly([q(h*.70, -w*1.03), q(h*.70 + 5, -w*1.0), q(h*.70 + 5, w*1.0), q(h*.70, w*1.0)]), COPPER, bevel=2.5, grain=.05, spec=.6, outline=1)
    rails(p, 70, 330, corner=True); brace(p, BR, COPPER, STONE, ki=dict(grain=.3)); glyphs(p, [(4, 140, M), (4, M, 140)], .8)
    round_boss(p, c, 38, COPPER, STONE, COPPER, kf=dict(grain=.3)); orb(p, c, 18.5); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-16-e), (x-112, y-16-e), (x-112, y-11-e), (x-72, y-11-e), (x-72, y-15-e), (x-52, y-15-e), (x-48, y-7-e), (x+e*1.7, y), (x-48, y+7+e), (x-52, y+15+e), (x-72, y+15+e), (x-72, y+11+e), (x-112, y+13+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; c = (256, 136); p = P_(W, H, 31); Y = 176; J = []
    for s in (1, -1):
        for x0, y0, x1, y1, n, am, sd, w in ((20, 110, 62, 4, 7, 11, 3, 1.1), (44, 56, 98, 26, 5, 7, 7, .6), (40, 120, 186, 58, 9, 11, 15, .9), (128, 84, 150, 40, 4, 6, 19, .5), (60, 150, 212, 132, 9, 8, 23, .7)): J.append((jag(256 + s*x0, y0, 256 + s*x1, y1, n, am, sd + (s > 0)*50), w))
    J.append((jag(256, 90, 252, 0, 7, 9, 33), 1.0)); bolts(p, J, 6, BOLT, bloom=10)
    for s in (1, -1): horn(p, coil(256 + s*26, 122, -90 + s*52, 268, s*.9, s*8.6, 1.25, 110), 22, HORN, 20)
    saddle(p, W, SEAT(W, Y, 452), COPPER, STONE, ki=dict(grain=.3)); glyphs(p, [(i, 256 + s*d, Y) for i, d in ((0, 102), (2, 134)) for s in (1, -1)], .95)
    round_boss(p, c, 58, COPPER, STONE, None, 10, kf=dict(grain=.3)); p.metal(circ(c, 44), COPPER, bevel=5, grain=.08, wear=.9, spec=.6, sh=SOFT); orb(p, c, 38.5); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46; bolts(p, [(jag(160 + s*a, y + 8, 160 + s*b, e, 6, 7, sd + (s > 0)*9), w) for s in (1, -1) for a, b, e, sd, w in ((20, 52, 124, 3, .9), (34, 96, 96, 5, .7))] + [(jag(160, y, 162, 126, 6, 7, 2), 1)], 4.4, BOLT, bloom=7)
    saddle(p, W, SEAT(W, y, 276, 17), COPPER, STONE, ki=dict(grain=.3)); glyphs(p, [(5, 218, y), (5, 102, y)], .85); round_boss(p, (160, y), 31, COPPER, STONE, COPPER, kf=dict(grain=.3)); orb(p, (160, y), 15.5); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, bounce='#3a9cff')
def edge_v(): return edge_piece(rails, True, seed=72, bounce='#3a9cff')
