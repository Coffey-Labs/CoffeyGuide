# Rogue (Subtlety): the grip gone black-violet, crescent knives, smoke, and a masked face you notice too late.
from kit import *
DUSK = [(0, '#050409'), (.24, '#191526'), (.46, '#383150'), (.64, '#625a80'), (.82, '#a49cc4'), (1, '#f0ecff')]
GRIP = [(0, '#020104'), (.26, '#0c0914'), (.5, '#1b1628'), (.7, '#312a44'), (.88, '#5a5074'), (1, '#a098bc')]
PEWT = [(0, '#08070c'), (.24, '#272433'), (.46, '#524d66'), (.64, '#837d98'), (.82, '#c0bad0'), (1, '#f8f6ff')]
TEAL = [(0, '#032a2a'), (.25, '#0a6460'), (.45, '#26b8a6'), (.62, '#74eed8'), (.8, '#ccfff2'), (1, '#ffffff')]
EDGE = [(0, '#0a0c12'), (.24, '#303a46'), (.46, '#6c8290'), (.64, '#a8c4cc'), (.82, '#def4f4'), (1, '#ffffff')]
SMOKE = [(0, '#0b0913'), (.26, '#231e34'), (.5, '#463e60'), (.7, '#70678e'), (.88, '#a79fc2'), (1, '#dcd6ec')]; G = '#58e6d0'
P_ = lambda w, h, s: piece(w, h, s, '#3aa89c', (.92, .90, 1.0)); R = variant('rogue', DARK=DUSK, GRIP=GRIP, BRASS=PEWT, VENOM=TEAL)
def smoke(p, x, y, a, L, w, k0, k1, f=lambda g: g):
    sp = coil(x, y, a, L, k0, k1, 1.7, 70); p.metal(f(poly(limb(sp, lambda t: w*(.35 + .65*math.sin(math.pi*min(1, t*1.15 + .12)))*(1 - t)**.45 + .4))), SMOKE, bevel=w*1.2, profile='round', depth=.6, grain=.10, graincell=10, wear=.3, spec=.10, gloss=12, outline=1.1, bounce=.22)
def sickle(p, x, y, a, L, w, bend): sabre(p, x, y, a, L, w, PEWT, bend, EDGE, 1.05)
BR = lambda e: [(88, A-4-e), (128, A-4-e), (152, A-12-e), (144, M-6), (176+e*1.5, M), (144, M+6), (152, B+12+e), (128, B+4+e), (88, B+4+e)]
def face(p, c, k):
    T = lambda d: f'<g transform="translate({c[0]} {c[1]}) scale({k})"><path d="{d}"/></g><g transform="translate({c[0]} {c[1]}) scale({-k} {k})"><path d="{d}"/></g>'
    p.metal(T('M-.5 4 C14 14 40 14 52 4 C50 30 30 52 -.5 62Z'), GRIP, bevel=16*k, depth=.7, grain=.12, graincell=9, wear=.6, spec=.15, sh=SOFT)                                                 # the scarf
    for d in ('M8 20 C22 22 38 18 47 10 L46 15 C36 24 20 27 6 25Z', 'M4 36 C16 38 30 32 40 22 L37 29 C28 39 14 44 2 42Z'): p.metal(T(d), SMOKE, bevel=3*k, depth=.7, grain=.05, spec=.1, outline=.9, shadow=False)
    p.metal(T('M-.5 -24 C14 -34 42 -42 74 -38 C70 -14 60 14 38 18 C22 20 11 9 -.5 6Z'), DUSK, bevel=9*k, depth=.9, grain=.06, wear=1, spec=.6); p.recess(T('M8 -2 C16 -18 40 -24 58 -20 C54 0 40 10 26 9 C16 8 10 4 8 -2Z'), .9, 1.5)
    eye = T('M13 -2 C22 -13 38 -17 53 -15 C48 -2 38 5 27 5 C20 5 15 2 13 -2Z'); p.over(rgb('#03100f'), p.mask(eye)); glowshape(p, T('M17 -2 C25 -10 38 -13 49 -12 C44 -3 36 2 28 2 C22 2 19 0 17 -2Z'), TEAL, G, bloom=9*k, hot=1.6, k=1); p.gem([(c[0], c[1] - 27*k), (c[0] + 6*k, c[1] - 16*k), (c[0], c[1] - 3*k), (c[0] - 6*k, c[1] - 16*k)], TEAL, glow=G, seed=4)
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for x, L, w in ((206, 44, 6), (176, 62, 7.5), (142, 78, 9)): smoke(p, x, A + 4, -78, L, w, .3, 7.5); smoke(p, A + 4, x, 168, L, w, -.3, -7.5)
    for s in (1, -1): sickle(p, *c, -135 + s*14, 92, 10, s*1.1); sickle(p, *c, -135 + s*50, 76, 7.5, s*1.0)
    R.rails(p, 70, 330, corner=True); brace(p, BR, DUSK, GRIP); p.gem(ngon((139, M), 6.5, 4), TEAL, glow=G, seed=3); p.gem(ngon((M, 139), 6.5, 4), TEAL, glow=G, seed=3); round_boss(p, c, 37, DUSK, GRIP, PEWT); p.metal(circ(c, 17.5), GRIP, bevel=3, grain=.05, spec=.3, sh=SOFT); glowshape(p, crescent((c[0] + 1, c[1]), 13.5, -45, 40, .36), TEAL, G, 6); return p.finish()
SEAT = lambda W, y, x, d=24: (lambda e: [(W/2, y-13-e), (x-100, y-12-e), (x-72, y-21-e), (x-70, y-7-e), (x+e*1.8, y), (x-70, y+7+e), (x-72, y+21+e), (x-100, y+12+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; c = (256, 120); p = P_(W, H, 31); Y = 176
    for s in (1, -1):
        for d, L, w, a in ((168, 64, 8, 82), (132, 92, 10, 86)): smoke(p, 256 + s*d, Y, -90 + s*(90 - a), L, w, s*.4, s*7.5)
    for s in (1, -1): sickle(p, 256 + s*18, 150, -90 + s*88, 196, 13, -s*1.75); sickle(p, 256 + s*12, 140, -90 + s*46, 152, 11, -s*1.5)
    for s in (1, -1): smoke(p, 256 + s*62, Y, -90 + s*18, 84, 11, s*.5, s*6.5)
    saddle(p, W, SEAT(W, Y, 452), DUSK, GRIP)
    for s in (1, -1):
        for d in (100, 140): p.gem(ngon((256 + s*d, Y), 7, 4), TEAL, glow=G, seed=d)
    p.metal(circ((256, 126), 60), DUSK, bevel=6, grain=.08, wear=1, spec=.5); p.metal(circ((256, 126), 53), GRIP, bevel=4, grain=.10, spec=.15, sh=SOFT, tint=lambda s, col, L, d: col*.6); face(p, (256, 120), .96); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): smoke(p, 160 + s*62, y + 4, 90 - s*10, 62, 7, -s*.3, -s*7); sickle(p, 160 + s*8, y, 90 - s*46, 88, 8.5, s*1.5)
    saddle(p, W, SEAT(W, y, 276, 16), DUSK, GRIP); round_boss(p, (160, y), 31, DUSK, GRIP, PEWT); p.metal(circ((160, y), 15), GRIP, bevel=3, grain=.05, spec=.3, sh=SOFT); glowshape(p, crescent((160, y + 1), 11.5, -90, 40, .36), TEAL, G, 6); return p.finish()
edge_h, edge_v = edges(R.rails, '#3aa89c')
