# Priest (Holy): a cathedral of white marble, lit windows in the rails, spires on the corners, a star in stained glass.
from kit import *
MARBLE = [(0, '#2a2320'), (.24, '#87796c'), (.46, '#c4b8aa'), (.64, '#e8e0d5'), (.82, '#fbf8f2'), (1, '#ffffff')]
GOLD = [(0, '#1c0e03'), (.24, '#604216'), (.46, '#a9803d'), (.64, '#dab76e'), (.82, '#f9e7b2'), (1, '#ffffff')]
LIT = [(0, '#7a3c08'), (.3, '#e29a2e'), (.6, '#ffdc86'), (1, '#fffdf0')]
GLASS = {'rose': [(0, '#4a0c24'), (.4, '#c2356a'), (.75, '#ff94b4'), (1, '#ffe6ee')], 'sky': [(0, '#08284f'), (.4, '#2478c4'), (.75, '#7cc8ff'), (1, '#e6f7ff')], 'amber': [(0, '#5a2a02'), (.4, '#dd8a14'), (.75, '#ffd060'), (1, '#fff6d4')], 'teal': [(0, '#04332f'), (.4, '#17907c'), (.75, '#70e0c4'), (1, '#e4fff6')]}
P_ = lambda w, h, s: piece(w, h, s, '#ffe0a0', (.90, .95, 1.0)); G = '#ffe7a8'
def lancet(x, y0, y1, w): h = y0 - y1; return f'<path d="M{x-w} {y0} L{x-w} {y1+min(h*.55, w*1.7)} Q{x-w} {y1+w*.35} {x} {y1} Q{x+w} {y1+w*.35} {x+w} {y1+min(h*.55, w*1.7)} L{x+w} {y0}Z"/>'
def lit(p, g, k=1.0, bloom=4):
    m = p.mask(g); p.rgb *= (1 - blur(m, 1.6*SS)*.62)[..., None]; n = fbm(m.shape, 9*SS, 2, 5); core = blur(m, 1.5*SS)*m; p.emit(m, ramp(np.clip(-.16 + .98*core + (n - .5)*.22, 0, 1), LIT), k, bloom=bloom*1.5)
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), MARBLE, bevel=6, depth=.8, grain=.05, graincell=26, wear=.4, spec=.35, bounce=.12, mottle=.16)
    xs = [x for x in range(-120, 720, 16) if x0 + 9 < x < x1 - 2 and not (corner and x < 180) and (x//16) % 8 not in (0, 7)]; g = ''.join(lancet(x, B - 7, A + 7.5, 4.4) for x in xs); p.metal(f(''.join(lancet(x, B - 6, A + 5.2, 6.6) for x in xs)), GOLD, bevel=2, grain=.03, spec=.5, outline=.8, sh=dict(amt=.5, soft=1, dx=.5, dy=.8)); lit(p, f(g), .95, 3.5)
    if not corner:
        for c in range(0, 720, 128):
            if x0 < c - 8 < x1: p.metal(f(''.join(circ((c - 8 + u, M + v), 5.2) for u, v in ((5, 0), (-5, 0), (0, 5), (0, -5)))), GOLD, bevel=3.6, grain=.03, spec=.6, outline=1); lit(p, f(circ((c - 8, M), 3.4)), .9, 3)
    lips(p, f, x0, x1, GOLD, w=5.5, spec=.5)
def spire(p, x, y, a, h, w, f=lambda g: g):
    """A pinnacle: buttressed shaft with one lit window, a tall cap with crockets, and a gold finial."""
    q = at(x, y, a); b = h*.50; P = lambda *v: poly([q(u, t) for u, t in v]); p.metal(f(P((-6, -w), (b, -w), (b, w), (-6, w))), MARBLE, bevel=4, grain=.05, graincell=14, wear=.6, spec=.35, bounce=.12)
    p.metal(f(P((b - 1, -w*1.28), (b + 4, -w*1.28), (b + 4, w*1.28), (b - 1, w*1.28))), GOLD, bevel=2.5, grain=.04, spec=.6, outline=1); g = ''
    for i in range(3): t = .22 + i*.24; u = b + 4 + (h - b - 4)*t; z = w*(1 - t)*1.05; g += P((u - 2.5, -z), (u + 2.4, -z - w*.42), (u + 3, -z + .8)) + P((u - 2.5, z), (u + 2.4, z + w*.42), (u + 3, z - .8))
    p.metal(f(g), GOLD, bevel=2, grain=.03, spec=.5, outline=.9); p.metal(f(P((b + 4, -w*1.0), (h, 0), (b + 4, w*1.0))), MARBLE, bevel=w, profile='ridge', depth=1.15, grain=.05, graincell=14, wear=.8, spec=.4, bounce=.15); p.metal(f(circ(q(h), max(2.2, w*.30))), GOLD, bevel=3, grain=.02, spec=.8, outline=1)
    k = w*.50; lit(p, f(poly([q(b*.16, -k), q(b*.62, -k), q(b*.76, -k*.72), q(b*.88, 0), q(b*.76, k*.72), q(b*.62, k), q(b*.16, k)])), .95, 4)
def rose(p, c, R, n=8, order=('rose', 'sky', 'amber', 'sky')):
    """A rose window: petals of stained glass in gold tracery, lit from behind."""
    X, Y = p.grid(); r = np.hypot(X - c[0], Y - c[1])/R; p.shadow(p.mask(circ(c, R)), dx=1, dy=2, soft=2, amt=.7); allm = None; N = fbm(X.shape, 7*SS, 3, 8)
    def pane(g, kind):
        nonlocal allm; m = p.mask(g); allm = m if allm is None else np.maximum(allm, m); p.over(ramp(.86 - .42*r + (N - .5)*.55, GLASS[kind]), m); p.emit(m*.55, ramp(np.full(m.shape, .7, np.float32), GLASS[kind]), .55, bloom=R*.09, add=False)
    for i in range(n):
        a = math.degrees(i*2*math.pi/n - math.pi/2); q = at(*c, a); w = R*.245*8/n; pane('<path d="M{} {} C{} {} {} {} {} {} A{} {} 0 0 1 {} {} C{} {} {} {} {} {}Z"/>'.format(*q(R*.30), *q(R*.45, -w*.5), *q(R*.55, -w), *q(R*.66, -w), w, w, *q(R*.66, w), *q(R*.55, w), *q(R*.45, w*.5), *q(R*.30)), order[i % len(order)]); q2 = at(*c, a + 180/n); pane(circ(q2(R*.79), R*.085*8/n), 'teal')
    disc = np.clip(p.mask(circ(c, R)) - allm*1.0, 0, 1); p.metal(disc, GOLD, bevel=3, grain=.04, wear=.9, spec=.55, outline=.7, shadow=False)
    p.metal(nova(c, 8, R*.15, R*.46, math.pi/2, .66), MARBLE, bevel=R*.1, profile='ridge', depth=1.2, grain=.03, spec=.7, sh=SOFT, bounce=.2); m = p.mask(circ(c, R*.10)); p.emit(m, '#ffffff', 1, bloom=R*.2)
BR = lambda e: [(88, A-5-e), (130, A-5-e), (136, A-9-e), (146, A-6-e), (150, M-7-e*.6), (172+e*1.5, M), (150, M+7+e*.6), (146, B+6+e), (136, B+9+e), (130, B+5+e), (88, B+5+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for x, h, w in ((219, 20, 7), (195, 33, 8), (168, 48, 9.5), (137, 64, 11)): spire(p, x, A + 4, -90, h, w, both)
    for a, h, w in ((-104, 78, 9), (-166, 78, 9), (-135, 112, 14)): spire(p, *at(*c, a)(28), a, h - 28, w)
    rails(p, 70, 330, corner=True); brace(p, BR, GOLD, MARBLE); lit(p, both(poly(ngon((141, M), 6, 4))), .95, 4); p.metal(circ(c, 38), GOLD, bevel=6, grain=.05, wear=.9, spec=.55); p.metal(circ(c, 31.5), MARBLE, bevel=4, grain=.04, spec=.4, sh=SOFT); rose(p, c, 27, 8); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-15-e), (x-90, y-14-e), (x-82, y-19-e), (x-66, y-19-e), (x-60, y-10-e), (x-36, y-7-e), (x+e*1.7, y), (x-36, y+7+e), (x-60, y+10+e), (x-66, y+19+e), (x-82, y+19+e), (x-90, y+14+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; c = (256, 114); p = P_(W, H, 31); Y = 176; S = lambda g: sym(g, W)
    p.metal(star(c, 32, 52, 112, .082, math.pi/2, .80), GOLD, bevel=5, profile='ridge', depth=1.2, grain=.05, wear=.9, spec=.45)
    for d, h, w in ((166, 46, 8.5), (138, 74, 10), (106, 104, 12), (72, 134, 14)): spire(p, 256 + d, Y - 6, -90, h, w, S)
    og = lambda e: f'<path d="M{256-60-e} {Y} L{256-60-e} {112} C{256-60-e} {66-e*.6} {256-26-e*.4} {36-e} 256 {14-e*1.7} C{256+26+e*.4} {36-e} {256+60+e} {66-e*.6} {256+60+e} 112 L{256+60+e} {Y}Z"/>'
    p.metal(og(0), GOLD, bevel=5, grain=.05, wear=.9, spec=.55); p.metal(og(-6), MARBLE, bevel=5, grain=.05, graincell=18, spec=.35, sh=SOFT, bounce=.12); lit(p, ''.join(lancet(256 + x, Y - 10, Y - 27 + abs(x)*.05, 6) for x in (-44, -27, 27, 44)), .95, 4); lit(p, poly([(256, 32), (263, 48), (256, 58), (249, 48)]), .95, 4)
    saddle(p, W, SEAT(W, Y, 452), GOLD, MARBLE); lit(p, S(''.join(lancet(256 + d, Y + 8, Y - 9, 4.6) for d in (74, 90, 106)) + poly(ngon((256 + 136, Y), 7, 4))), .95, 4); p.metal(circ(c, 51), GOLD, bevel=5.5, grain=.05, wear=.9, spec=.6); rose(p, c, 46, 12, ('rose', 'amber', 'sky')); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1):
        for d, h, w in ((56, 38, 7), (34, 56, 8.5)): spire(p, 160 + s*d, y + 4, 90, h, w)
    spire(p, 160, y + 4, 90, 72, 11); saddle(p, W, SEAT(W, y, 276, 17), GOLD, MARBLE); lit(p, sym(poly(ngon((216, y), 7, 4)), W), .95, 4); p.metal(circ((160, y), 31), GOLD, bevel=5.5, grain=.05, wear=.9, spec=.55); rose(p, (160, y), 25.5, 8); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, bounce='#ffe0a0')
def edge_v(): return edge_piece(rails, True, seed=72, bounce='#ffe0a0')
