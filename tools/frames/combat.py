# Rogue (Combat): the same wrapped grip in oxblood and brass, cutlasses and a gold coin. A brawler, so no venom.
from kit import *
STEEL = [(0, '#08080a'), (.24, '#2c2f34'), (.46, '#646a72'), (.64, '#a0a7ae'), (.82, '#dde2e5'), (1, '#ffffff')]
OX = [(0, '#0a0202'), (.26, '#2e0a08'), (.5, '#5c1a12'), (.7, '#8a3422'), (.88, '#c26a48'), (1, '#f0b890')]
BRASS = [(0, '#150902'), (.24, '#4b2a07'), (.46, '#8f5f14'), (.64, '#cb962e'), (.82, '#f4d074'), (1, '#fff8da')]
AMB = [(0, '#3a1400'), (.25, '#934204'), (.45, '#e08a10'), (.62, '#ffc440'), (.8, '#ffeaa0'), (1, '#ffffff')]; G = '#ffb838'
P_ = lambda w, h, s: piece(w, h, s, '#e0822a', (.90, .96, 1.0)); R = variant('rogue', DARK=STEEL, GRIP=OX, BRASS=BRASS, VENOM=AMB, lips=lambda p, f, x0, x1, st, **k: lips(p, f, x0, x1, BRASS, **k))
def coin(p, c, r):
    p.metal(circ(c, r), BRASS, bevel=r*.16, grain=.06, wear=1, spec=.6); p.metal(circ(c, r*.84), BRASS, bevel=r*.10, depth=.6, grain=.08, wear=1, spec=.4, sh=SOFT, tint=lambda s, col, L, d: ramp(L*.74, BRASS)); studs(p, ngon(c, r*.92, 20), r*.045, BRASS)
    p.metal(nova(c, 8, r*.20, r*.72, alt=.60), BRASS, bevel=r*.2, profile='ridge', depth=1.25, grain=.04, wear=1, spec=.6, sh=SOFT); p.gem(ngon(c, r*.24, 8, .39), AMB, glow=G, seed=5)
def cutlass(p, x, y, a, L, w, bend):
    q = at(x, y, a); s = 1 if bend > 0 else -1; p.metal(poly([q(-30, -3.8), q(2, -4.4), q(2, 4.4), q(-30, 3.8)]), OX, bevel=4, grain=.2, graincell=4, spec=.3); sabre(p, x, y, a, L, w, STEEL, bend)
    p.metal(poly(limb([q(-32, 0), q(-34, s*9), q(-20, s*16), q(-4, s*15), q(5, s*9)], lambda t: 3.2)), BRASS, bevel=3, grain=.05, spec=.6); p.metal(poly([q(-2, -w*1.5), q(8, -w*1.9), q(6, 0), q(8, w*1.9), q(-2, w*1.5), q(-5, 0)]), BRASS, bevel=4.5, grain=.07, wear=.9, spec=.6); p.metal(circ(q(-33), 5.5), BRASS, bevel=5, grain=.05, spec=.8)
BR = lambda e: [(88, A-5-e), (126, A-5-e), (134, A-10-e), (148, A-5-e), (150, M-7-e*.6), (172+e*1.5, M), (150, M+7+e*.6), (148, B+5+e), (134, B+10+e), (126, B+5+e), (88, B+5+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for x, L, a in ((210, 34, -48), (184, 48, -52), (156, 62, -56)): sabre(p, x, A + 6, a, L, 7, STEEL, .75); sabre(p, A + 6, x, 90 - a, L, 7, STEEL, -.75)
    sabre(p, *c, -126, 88, 11, STEEL, .75); sabre(p, *c, -144, 88, 11, STEEL, -.75); R.blade(p, *c, -135, 116, 9, STEEL)
    for a in (-102, -168): q = at(*c, a); p.metal(poly([q(30, -9), q(52, -5), q(60, 0), q(52, 5), q(30, 9)]), BRASS, bevel=6, profile='ridge', grain=.07, wear=.9, spec=.6)
    R.rails(p, 70, 330, corner=True); brace(p, BR, BRASS, OX); p.gem(ngon((140, M), 6.5, 4), AMB, glow=G, seed=3); p.gem(ngon((M, 140), 6.5, 4), AMB, glow=G, seed=3); coin(p, c, 37); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-14-e), (x-98, y-13-e), (x-84, y-19-e), (x-66, y-13-e), (x-50, y-8-e), (x+e*1.7, y), (x-50, y+8+e), (x-66, y+13+e), (x-84, y+19+e), (x-98, y+13+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; c = (256, 138); p = P_(W, H, 31); Y = 176
    for s in (1, -1): sabre(p, c[0], c[1] + 20, -90 + s*84, 178, 12, STEEL, -s*.62)
    R.blade(p, c[0], c[1], -90, 132, 11, STEEL)
    for s in (-1, 1): cutlass(p, *at(*c, -90 + s*47)(66), -90 + s*47, 104, 14, s*-.75)
    saddle(p, W, SEAT(W, Y, 452), BRASS, OX)
    for s in (1, -1):
        for d in (92, 122): p.gem(ngon((256 + s*d, Y), 7, 4), AMB, glow=G, seed=d)
    coin(p, c, 50); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): sabre(p, 160, y, 90 - s*48, 74, 9, STEEL, s*.6)
    R.blade(p, 160, y, 90, 74, 9, STEEL); saddle(p, W, SEAT(W, y, 276, 17), BRASS, OX); coin(p, (160, y), 31); return p.finish()
edge_h, edge_v = edges(R.rails, '#e0822a')
