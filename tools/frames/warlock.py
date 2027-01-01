# Warlock (Demonology): a chain drawn over fel fire, sweeping horns, and a demon's skull that still looks back.
from kit import *; from fire import lick
IRON = [(0, '#040406'), (.3, '#12121a'), (.55, '#272736'), (.75, '#484a62'), (.92, '#83869f'), (1, '#dadcea')]
PEWT = [(0, '#07060b'), (.24, '#241f33'), (.46, '#4d4668'), (.64, '#7d759f'), (.82, '#bbb4d8'), (1, '#f6f2ff')]
CHAIN = [(0, '#040406'), (.24, '#17161f'), (.46, '#35323f'), (.64, '#5d586b'), (.82, '#9a94aa'), (1, '#eeeaf6')]
BONE = [(0, '#1b110a'), (.24, '#5d4933'), (.46, '#9f8864'), (.64, '#d0bb92'), (.82, '#f2e6c8'), (1, '#ffffff')]
HORN = [(0, '#050304'), (.24, '#1f1517'), (.46, '#443238'), (.64, '#765c62'), (.82, '#b89d9c'), (1, '#f4e4dc')]
FELD = [(0, '#021402'), (.3, '#0a3f06'), (.52, '#1f8010'), (.72, '#4cc41e'), (.9, '#a5f24e'), (1, '#e8ffb0')]
FELH = [(0, '#0a3a02'), (.28, '#279108'), (.5, '#66d41a'), (.7, '#b0f83e'), (.88, '#e6ff96'), (1, '#ffffff')]
GEM = [(0, '#031f04'), (.25, '#0c5f0c'), (.45, '#35c41c'), (.62, '#92f83c'), (.8, '#e0ffa0'), (1, '#ffffff')]
FV = [(0, '#0a4a00'), (.4, '#3fc40e'), (.72, '#a0ff3c'), (1, '#f2ffc8')]
P_ = lambda w, h, s: piece(w, h, s, '#62e020', (.96, .88, 1.0)); G = '#6cf02a'
def chainlinks(p, f, x0, x1, corner=False):
    ov = lambda x, y, a, b: f'M{x-a} {y}a{a} {b} 0 1 0 {2*a} 0a{a} {b} 0 1 0 {-2*a} 0Z'; xs = [x for x in range(-128, 768, 32) if x0 - 20 < x < x1 + 20 and not (corner and x < 150)]
    side = ''.join(f'<rect x="{x-13}" y="{M-3.4}" width="26" height="6.8" rx="3.4"/>' for x in xs if (x // 32) % 2); face = ''.join(f'<path fill-rule="evenodd" d="{ov(x, M, 20, 9)}{ov(x, M, 13, 3.8)}"/>' for x in xs if not (x // 32) % 2)
    k = dict(grain=.1, wear=1, spec=.6, outline=1.3, sh=dict(amt=.8, soft=1.6, dx=1, dy=2)); p.metal(f(side), CHAIN, bevel=3.4, **k); p.metal(f(face), CHAIN, bevel=3.2, **k)
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), IRON, bevel=5, grain=.24, graincell=13, wear=.9, spec=.4); p.recess(f(rect(x0, A + 7, x1, B - 7)), .7, 2); seam(p, x0, vertical, corner, 377, FV, .95, 14, 1.6, 3.4, 5); lips(p, f, x0, x1, IRON, w=7, spec=.6, grain=.1); chainlinks(p, f, x0, x1, corner)
BR = lambda e: [(88, A-5-e), (126, A-5-e), (150, A-14-e), (141, A+2), (152, M-6), (176+e*1.5, M), (152, M+6), (141, B-2), (150, B+14+e), (126, B+5+e), (88, B+5+e)]
def fel(p, licks, stops, base, reach, f=lambda g: g, extra='', bevel=9, k=.16):
    def t(s, col, L, d): X, Y = s.grid(); q = np.clip((base - (np.minimum(X, Y) if f is both else Y)) / reach, 0, 1); return ramp(np.clip(L + k*(1 - 2*q), 0, 1), stops)
    p.metal(f(''.join(lick(*l) for l in licks)) + extra, stops, bevel=bevel, profile='ridge', depth=1.1, grain=.09, graincell=15, wear=.7, spec=.28, gloss=16, outline=1.5, tint=t, bounce=.12)
def corner():
    p = P_(256, 256, 11); c = (88, 88); Y = A + 2; r = lambda L, w, a, ln: rot(lick(88, 64, L, ln, w), a, c)
    fel(p, [(120, Y, 50, 24, 12), (146, Y, 38, 24, 11), (170, Y, 27, 21, 9), (192, Y, 16, 17, 7)], FELD, A, 60, both, r(64, 15, -45, 12), 10); fel(p, [(112, Y, 32, 17, 9), (134, Y, 24, 17, 8), (156, Y, 16, 15, 6)], FELH, A, 50, both, r(44, 11, -45, 9), 8)
    horn(p, chain(((94, 78), (112, 44), (120, 22), (164, 24)), ((164, 24), (188, 25), (204, 20), (212, 3))), 13, HORN, 16); horn(p, chain(((78, 94), (44, 112), (22, 120), (24, 164)), ((24, 164), (25, 188), (20, 204), (3, 212))), 13, HORN, 16)
    horn(p, coil(76, 76, -152, 84, 1.0, 1.2, 1), 10, HORN, 10); horn(p, coil(76, 76, -118, 84, -1.0, -1.2, 1), 10, HORN, 10)
    rails(p, 70, 330, corner=True); brace(p, BR, IRON, None); p.gem(ngon((138, M), 7, 4), GEM, glow=G, seed=3); p.gem(ngon((M, 138), 7, 4), GEM, glow=G, seed=3)
    p.metal(star(c, 8, 28, 50, .2, math.pi/8), IRON, bevel=5, profile='ridge', grain=.1, wear=1, spec=.5); round_boss(p, c, 37, PEWT, IRON, PEWT); p.gem(ngon(c, 17, 8, .39), GEM, glow=G, seed=5); return p.finish()
def skull(p, c, k):
    T = lambda d, x='': f'<g transform="translate({c[0]} {c[1]}) scale({k})"><path d="{d}" {x}/></g>'; both_ = lambda d, x='': T(d, x) + f'<g transform="translate({c[0]} {c[1]}) scale({-k} {k})"><path d="{d}" {x}/></g>'
    half = 'M-.5 -58 C34 -60 54 -38 52 -10 C51 2 46 8 48 16 C49 25 38 30 33 32 L30 46 C28 56 22 60 20 68 L10 74 L-.5 75Z'
    p.metal(both_(half), BONE, bevel=22*k, profile='round', depth=.62, grain=.20, graincell=11, wear=1, spec=.3, gloss=16, outline=2, bounce=.2, grime=.9)
    p.metal(both_('M4 -6 C10 -20 30 -28 52 -24 L50 -12 C36 -14 20 -8 8 6Z'), BONE, bevel=6*k, grain=.15, graincell=9, wear=1, spec=.35, sh=dict(amt=.7, soft=2, dx=.6, dy=2.5))      # heavy brow
    sock = both_('M9 4 C16 -8 34 -12 43 -6 C46 6 38 19 25 19 C14 19 8 13 9 4Z'); m = p.mask(sock); p.over(rgb('#050805'), blur(m, .8*SS)*m); X, Y = p.grid()
    for s in (1, -1):
        u, v = (X - c[0] - s*26*k)/(15*k), (Y - c[1] - 6*k)/(9*k); e = np.exp(-(u*u + v*v)*1.1) * m; p.emit(e, ramp(.25 + e*.8, FV), 1, bloom=8*k); p.over(rgb('#f4ffd8'), np.exp(-(u*u + v*v)*6)*m*.95)
    n = p.mask(both_('M0 18 C5 22 10 32 9 37 C6 38 3 34 0 32Z')); p.over(rgb('#0a0604'), n*.92); cr = p.mask(T('M-10 -56 L-4 -44 L-12 -34 L-5 -22 M34 -44 L28 -36 L33 -28', 'fill="none" stroke="#fff" stroke-width="1.8"')); p.over(rgb('#1a0f08'), cr*.7)
    for i, x in enumerate((-18, -11, -4, 4, 11, 18)): h = 17 if abs(x) == 18 else 10; p.metal(T(f'M{x-3.4} 48 L{x+3.4} 48 L{x+2.6} {48+h*.6} L{x} {48+h} L{x-2.6} {48+h*.6}Z'), BONE, bevel=3*k, grain=.04, spec=.5, outline=1, sh=dict(amt=.7, soft=1, dx=.4, dy=1))
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-14-e), (x-104, y-13-e), (x-82, y-22-e), (x-76, y-9-e), (x-50, y-12-e), (x-44, y-5-e), (x+e*1.8, y), (x-44, y+5+e), (x-50, y+12+e), (x-76, y+9+e), (x-82, y+22+e), (x-104, y+14+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; c = (256, 128); p = P_(W, H, 31); Y = 176; S = lambda g: sym(g, W)
    fel(p, [(300, Y, 112, 30, 18), (330, Y, 88, 36, 16), (360, Y, 64, 38, 14), (389, Y, 43, 34, 12), (414, Y, 24, 26, 9)], FELD, Y, 120, S, '', 11); fel(p, [(296, Y, 74, 22, 13), (322, Y, 58, 27, 12), (349, Y, 41, 28, 10), (375, Y, 27, 24, 8)], FELH, Y, 85, S, '', 9)
    for s in (1, -1): q = lambda x, y: (256 + s*(x - 256), y); horn(p, chain((q(290, 100), q(334, 92), q(372, 104), q(386, 66)), (q(386, 66), q(393, 44), q(384, 20), q(366, 4))), 19, HORN, 18)
    for s in (1, -1): q = lambda x, y: (256 + s*(x - 256), y); horn(p, bez([q(278, 84), q(292, 56), q(296, 34), q(286, 8)]), 10, HORN, 10)
    saddle(p, W, SEAT(W, Y, 452), PEWT, IRON)
    for s in (1, -1):
        for d in (100, 134): p.gem(ngon((256 + s*d, Y), 7, 4), GEM, glow=G, seed=d)
    skull(p, c, 1.02); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): q = lambda x, y_: (160 + s*(x - 160), y_); horn(p, bez([q(182, y + 6), q(216, y + 20), q(222, y + 46), q(196, y + 74)]), 9, HORN, 10)
    p.metal(poly(limb([(160, y + 10), (160, y + 50), (160, y + 80)], lambda t: 9*(1 - t)**.8 + .3)), HORN, bevel=8, grain=.1, spec=.5); saddle(p, W, SEAT(W, y, 276, 17), PEWT, IRON)
    for q in (218, 102): p.gem(ngon((q, y), 7, 4), GEM, glow=G, seed=q)
    round_boss(p, (160, y), 31, PEWT, IRON, PEWT); p.gem(ngon((160, y), 14.5, 8, .39), GEM, glow=G, seed=8); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, bounce='#62e020')
def edge_v(): return edge_piece(rails, True, seed=72, bounce='#62e020')
