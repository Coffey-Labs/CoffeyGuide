# Hunter (Survival): the yew weathered and mossy, bound in trap iron; sprung jaws, spears and a sprig of cover.
from kit import *
WOOD = [(0, '#0a0803'), (.24, '#2a2410'), (.46, '#504822'), (.64, '#7a7040'), (.82, '#b0a674'), (1, '#e8e0bc')]
IRON = [(0, '#060706'), (.24, '#20261f'), (.46, '#475044'), (.64, '#77816f'), (.82, '#b9c1ac'), (1, '#f6faee')]
RUSTY = [(0, '#0c0503'), (.24, '#35190c'), (.46, '#64391f'), (.64, '#94613c'), (.82, '#c99a70'), (1, '#f6dcbc')]
LEAF = [(0, '#061006'), (.24, '#1a3616'), (.46, '#3b6528'), (.64, '#6c9840'), (.82, '#aecb74'), (1, '#f0ffd0')]
VIPER = [(0, '#03281a'), (.25, '#0b6040'), (.45, '#2cb070'), (.62, '#7cea9c'), (.8, '#d0ffd4'), (1, '#ffffff')]; G = '#6ee89a'
P_ = lambda w, h, s: piece(w, h, s, '#8cc870', (.92, .95, 1.0)); H_ = variant('hunter', WOOD=WOOD, BRONZE=IRON, EMER=VIPER, STEEL=IRON)
def jaw(p, c, r, a0, a1, n, tooth=18, w=7, out=True, stops=IRON):
    """One jaw of a sprung trap: a heavy bow with teeth along it."""
    g = ''
    for i in range(n): a = a0 + (a1 - a0)*(i + .5)/n; q = at(*c, a); h = math.radians((a1 - a0)/n)*r*.34; e = 1 if out else -1; g += poly([q(r, -h), q(r + e*(w + tooth), 0), q(r, h)])
    p.metal(g, stops, bevel=6, profile='ridge', depth=1.15, grain=.08, wear=1, spec=.55); p.metal(poly(limb([at(*c, a0 + (a1 - a0)*t)(r) for t in np.linspace(0, 1, 50)], lambda t: w)), stops, bevel=w*.9, grain=.12, graincell=9, wear=1, spec=.5)
    studs(p, [at(*c, a0 + (a1 - a0)*t)(r) for t in np.linspace(.04, .96, n//2 + 1)], w*.34, RUSTY)
def spear(p, x, y, a, L, w):
    q = at(x, y, a); p.metal(poly([q(0, -3.6), q(L*.80, -3.2), q(L*.80, 3.2), q(0, 3.6)]), WOOD, bevel=3.4, grain=.08, spec=.25, streak=(30, 2, 1, .4, 'xy')); s0 = at(x, y, a)(L - w*4.2); blade(p, *s0, a, w*4.2, w, IRON, shape=[(0, .30), (.12, .55), (.32, 1), (.60, .72), (1, 0)])
    p.metal(''.join(poly([q(L - w*4.2 - o, -4.6), q(L - w*4.2 - o + 3.6, -4.6), q(L - w*4.2 - o + 3.6, 4.6), q(L - w*4.2 - o, 4.6)]) for o in (0, 4.6, 9.2)), H_.SINEW, bevel=1.8, grain=.06, outline=.9)
def rails(p, x0, x1, vertical=False, corner=False):
    f = both if corner else (swap if vertical else (lambda v: v))
    if not corner: p.metal(f(''.join(poly([(x - 7, A + 3), (x, A - 13), (x + 7, A + 3)]) for o in range(-128, 768, 128) for x in range(o + 30, o + 100, 17) if x0 < x < x1)), IRON, bevel=6, profile='ridge', depth=1.1, grain=.08, wear=1, spec=.5)
    H_.rails(p, x0, x1, vertical, corner)
BR = lambda e: [(88, A-6-e), (122, A-6-e), (128, A-1-e), (150, A-1-e), (152, M-8-e*.7), (172+e*1.5, M), (152, M+8+e*.7), (150, B+1+e), (128, B+1+e), (122, B+6+e), (88, B+6+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for i, (x, a, L) in enumerate(((214, -28, 30), (196, -60, 30), (176, -30, 38))): leafy(p, x, A + 6, a, L, L*.25, LEAF, .5); leafy(p, A + 6, x, 90 - a, L, L*.25, LEAF, -.5)
    spear(p, *c, -135, 120, 10.5); jaw(p, c, 62, -224, -46, 11, 20, 7); jaw(p, c, 46, -214, -56, 8, 11, 4.5, stops=RUSTY); rails(p, 70, 330, corner=True); brace(p, BR, IRON, WOOD, ki=dict(streak=(40, 3, 1.5, .45, 'xy'))); p.gem(ngon((140, M), 6.5, 6), VIPER, glow=G, seed=3); p.gem(ngon((M, 140), 6.5, 6), VIPER, glow=G, seed=3)
    round_boss(p, c, 36, IRON, WOOD, RUSTY, kf=dict(streak=(30, 3, 1.2, .4, 'x'))); p.gem(ngon(c, 16.5, 8, .39), VIPER, glow=G, seed=5); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-15-e), (x-108, y-14-e), (x-104, y-18-e), (x-82, y-18-e), (x-78, y-9-e), (x-40, y-7-e), (x+e*1.7, y), (x-40, y+7+e), (x-78, y+9+e), (x-82, y+18+e), (x-104, y+18+e), (x-108, y+14+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; c = (256, 158); p = P_(W, H, 31); Y = 178
    for s in (1, -1):
        for x, a, L in ((150, 16, 44), (128, 46, 52), (108, 22, 56), (92, 56, 58)): leafy(p, 256 + s*x, Y - 4, -a if s > 0 else 180 + a, L, L*.25, LEAF, .45*s)
        spear(p, 256 + s*-20, 190, -90 + s*52, 198, 12)
    spear(p, 256, 190, -90, 184, 14); jaw(p, c, 92, -176, -4, 13, 25, 9); jaw(p, c, 68, -172, -8, 10, 14, 6, stops=RUSTY); saddle(p, W, SEAT(W, Y, 452), IRON, WOOD, ki=dict(streak=(50, 3, 1.6, .45, 'x')))
    studs(p, [(256 + s*d, Y) for s in (1, -1) for d in (97, 110)], 4.4, RUSTY)
    for s in (1, -1): p.gem(ngon((256 + s*134, Y), 7, 6), VIPER, glow=G, seed=3)
    round_boss(p, (256, 158), 43, IRON, WOOD, RUSTY, kf=dict(streak=(30, 3, 1.2, .4, 'x'))); p.gem(ngon((256, 158), 20, 8, .39), VIPER, glow=G, seed=7); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46
    for s in (1, -1): leafy(p, 160 + s*52, y + 6, 90 - s*34, 42, 10, LEAF, .4*s); leafy(p, 160 + s*66, y + 2, 90 - s*62, 40, 10, LEAF, -.4*s)
    spear(p, 160, y, 90, 80, 9); jaw(p, (160, y), 44, 14, 166, 9, 16, 6); saddle(p, W, SEAT(W, y, 276, 17), IRON, WOOD, ki=dict(streak=(50, 3, 1.6, .45, 'x'))); round_boss(p, (160, y), 30, IRON, WOOD, RUSTY); p.gem(ngon((160, y), 14, 8, .39), VIPER, glow=G, seed=8); return p.finish()
edge_h, edge_v = edges(rails, '#8cc870')
