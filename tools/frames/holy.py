# Holy: ivory enamel in bright gold, sun rays off the corners, laurel along the rails, a libram under its halo.
from frame import *
GOLD = [(0, '#1a0a02'), (.24, '#573009'), (.46, '#9c6716'), (.64, '#d29a33'), (.82, '#f6d276'), (1, '#fff8d8')]
IVORY = [(0, '#341c0c'), (.24, '#8a6238'), (.44, '#cfae7c'), (.62, '#f0dcb4'), (.82, '#fff5de'), (1, '#ffffff')]
SUN = [(0, '#5a2a03'), (.25, '#b4680c'), (.45, '#eda92a'), (.62, '#ffd866'), (.8, '#fff2b8'), (1, '#ffffff')]
ROSE = [(0, '#3d0a22'), (.25, '#8e2b58'), (.45, '#dd6b9f'), (.62, '#f8a3c8'), (.8, '#ffdcea'), (1, '#ffffff')]
M = (A + B) / 2; K = dict(bounce='#ffc860')
def P_(w, h, seed): p = Piece(w, h, seed=seed, **K); p.cool = (.84, .94, 1.0); return p
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v))
    p.metal(f(rect(x0, A, x1, B)), IVORY, bevel=6, grain=.07, graincell=24, wear=.3, grime=.5, spec=.35, mottle=.10, bounce=.12); p.recess(f(rect(x0, A + 7, x1, B - 7)), .35, 2)
    p.metal(f(rect(x0, M - 1.6, x1, M + 1.6)), GOLD, bevel=1.6, grain=.03, spec=.5, outline=.7, sh=dict(amt=.5, soft=1.2, dx=.6, dy=1))
    if not corner:
        d = ''.join(poly([(x, M-6.5), (x+11, M), (x, M+6.5), (x-11, M)]) for x in (64, 192, 320, 448, 576, -64)); p.metal(f(d), GOLD, bevel=4, grain=.05, profile='ridge', spec=.5, sh=dict(amt=.5, soft=1.2, dx=.6, dy=1))
    lips(p, f, x0, x1, GOLD, spec=.5)
def leaf(x, y, a, L, w): return poly(limb(coil(x, y, a, L, .3, -.5, 1, 30), lambda t: w * math.sin(math.pi * min(1, t * .93 + .07)) ** .8 + .1))
def laurel(x0, x1, y, n, L0, L1, s=1):
    """A sprig lying along the rail: paired leaves that shrink toward its tip."""
    g = ''
    for i in range(n):
        t = i / (n - 1); x = x0 + (x1 - x0) * t; L = L0 + (L1 - L0) * t; g += leaf(x, y - 3*(1-t), -58 * s + 10*t*s, L, L * .2)
    return g
def sun(p, c, R, rays, r1, alt=.68):
    p.metal(star(c, rays, R * .8, r1, math.pi / rays * .72, math.pi / 4, alt), GOLD, bevel=5, profile='ridge', depth=1.2, grain=.05, wear=.9, spec=.5)
def medal(p, c, R):
    p.metal(circ(c, R), GOLD, bevel=6, grain=.06, wear=.9, gloss=34, spec=.55); p.metal(circ(c, R*.82), IVORY, bevel=5, grain=.05, graincell=16, spec=.4, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5), bounce=.12)
    for q in ngon(c, R*.7, 8, math.pi/8): p.metal(circ(q, R*.065), GOLD, bevel=R*.065, grain=.02, spec=.9, outline=.8, sh=dict(amt=.5, soft=1, dx=.5, dy=.8))
    p.metal(circ(c, R*.56), GOLD, bevel=4, grain=.05, wear=.9, spec=.7)
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    p.metal(star(c, 16, 30, 88, .175, math.pi / 4, .74), GOLD, bevel=7, profile='ridge', depth=1.25, grain=.05, wear=.9, spec=.45); p.metal(star(c, 16, 30, 60, .10, math.pi / 4 + math.pi / 16, 1), IVORY, bevel=5, profile='ridge', grain=.04, spec=.3, bounce=.12)
    stem = poly(limb(bez([(112, A - 4), (150, A - 17), (196, A - 15), (244, A - 1)], 40), lambda t: 2.3 - 1.2 * t)); st = bez([(112, A - 4), (150, A - 17), (196, A - 15), (244, A - 1)], 9)
    lv = ''.join(leaf(x, y, a, 40 - 2.7*i, (40 - 2.7*i) * .2) for i, (x, y) in enumerate(st) if i for a in (-62 + 3*i, 14 + 2*i))
    p.metal(both(lv), GOLD, bevel=5, profile='ridge', depth=1.2, grain=.05, wear=.9, spec=.45); p.metal(both(stem), GOLD, bevel=2, grain=.03, spec=.5, outline=.8)
    rails(p, 70, 330, corner=True)
    br = lambda e: poly([(88, A-5-e), (136, A-5-e), (146, M-9-e), (158, M-7-e), (172+e*1.5, M), (158, M+7+e), (146, M+9+e), (136, B+5+e), (88, B+5+e)])
    p.metal(both(br(0)), GOLD, bevel=6, grain=.06, wear=.9, gloss=34, spec=.5); p.metal(both(br(-6.5)), IVORY, bevel=5, grain=.05, graincell=16, spec=.35, bounce=.12, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5))
    for q in (ngon((141, M), 7, 8), ngon((M, 141), 7, 8)): p.gem(q, ROSE, seed=4)
    medal(p, c, 37); p.gem(ngon(c, 17.5, 10, .3), SUN, glow='#ffd060', seed=5); return p.finish()
def top():
    from frost import seat
    W, H = 512, 256; c = (256, 118); p = P_(W, H, 31); Y = 176
    p.metal(star(c, 24, 52, 114, .118, math.pi / 2, .76), GOLD, bevel=7, profile='ridge', depth=1.25, grain=.05, wear=.9, spec=.45); p.metal(star(c, 24, 52, 84, .07, math.pi / 2 + math.pi / 24, 1), IVORY, bevel=5, profile='ridge', grain=.04, spec=.3, bounce=.12)
    X, Y_ = p.grid(); r = np.hypot(X - c[0], Y_ - c[1]); th = np.arctan2(Y_ - c[1], X - c[0]); g = np.clip(1.05 - r / 62 * .62 + .10 * np.cos(th * 24), 0, 1); dm = p.mask(circ(c, 54)); p.over(ramp(g, SUN), dm); p.emit(dm * np.clip(1 - r / 54, 0, 1), '#ffe08a', .6, bloom=9, add=False)
    ring = lambda a, b: f'<path fill-rule="evenodd" d="M{c[0]-a} {c[1]}a{a} {a} 0 1 0 {2*a} 0a{a} {a} 0 1 0 {-2*a} 0ZM{c[0]-b} {c[1]}a{b} {b} 0 1 0 {2*b} 0a{b} {b} 0 1 0 {-2*b} 0Z"/>'
    p.metal(ring(62, 50), GOLD, bevel=6, grain=.05, wear=.9, spec=.7, gloss=40)
    br = ''.join(leaf(296 + 152*t, Y - 8 - 30*math.sin(math.pi*min(1, t*1.1+.12))*(1-t*.6), a*(1) - 62 + 50*t, 46 - 24*t, (46 - 24*t)*.19) for t in np.linspace(0, 1, 9) for a in (0, 42))
    p.metal(sym(br, W), GOLD, bevel=5, profile='ridge', depth=1.2, grain=.05, wear=.9, spec=.45); seat(p, W, Y, GOLD, IVORY, bounce=.12)
    for d in (108, 146):
        for s in (1, -1): p.gem(ngon((c[0] + s*d, Y), 7.5, 8), ROSE, seed=d)
    # The libram, open on the seat.
    S = lambda g: sym(g, W); pg = lambda e, y: f'<path d="M256 {y+14-e*.3} C{240} {y-4-e} {212} {y-8-e} {186-e} {y-2-e} L{186-e} {y+60+e} C{212} {y+54+e} {240} {y+58+e} 256 {y+72+e}Z"/>'
    y = 112; p.metal(S(pg(7, y + 5)), GOLD, bevel=5, grain=.06, wear=.9, spec=.55); p.metal(S(pg(1.5, y + 2.5)), IVORY, bevel=3, grain=.05, spec=.2, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5), bounce=.1)
    p.metal(S(pg(-1.5, y)), IVORY, bevel=9, grain=.04, graincell=22, spec=.15, wear=.2, sh=dict(amt=.45, soft=1.2, dx=.5, dy=1), bounce=.1)
    ln = ''.join(f'<path d="M{197+ (i%2)*2} {y+9+i*7.2} C{214} {y+4+i*7.2} {234} {y+8+i*7.2} {248} {y+19+i*7.2}" stroke="#fff" stroke-width="1.7" fill="none"/>' for i in range(6)); p.over(rgb('#8a5a22'), p.mask(S(ln)) * .6)
    p.metal(rect(253.6, y + 10, 258.4, y + 74), GOLD, bevel=2.4, grain=.03, spec=.6)
    p.metal(poly([(256, y+62), (266, y+74), (256, y+94), (246, y+74)]), GOLD, bevel=4, spec=.6, grain=.04); p.gem([(256, y+66), (262, y+74), (256, y+87), (250, y+74)], ROSE, seed=9); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46; c = (160, y + 2)
    p.metal(star(c, 16, 24, 72, .17, math.pi / 2, .72), GOLD, bevel=6, profile='ridge', depth=1.25, grain=.05, wear=.9, spec=.45)
    w = lambda e: sym(poly([(160, y-16-e), (226, y-13-e), (240, y-8-e), (256, y-7-e), (276+e*1.6, y), (256, y+7+e), (240, y+8+e), (226, y+13+e), (160, y+18+e)]), W)
    p.metal(w(4), GOLD, bevel=6, grain=.06, wear=.9, gloss=34, spec=.5); p.metal(w(-4), IVORY, bevel=6, grain=.05, graincell=16, spec=.35, sh=dict(amt=.5, soft=1.5, dx=1, dy=1.5), bounce=.12)
    for q in (224, 96): p.gem(ngon((q, y), 7.5, 8), ROSE, seed=q)
    medal(p, c, 31); p.gem(ngon(c, 15, 10, .3), SUN, glow='#ffd060', seed=8); return p.finish()
def edge_h(): return edge_piece(rails, False, seed=71, **K)
def edge_v(): return edge_piece(rails, True, seed=72, **K)
