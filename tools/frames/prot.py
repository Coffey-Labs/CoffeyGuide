# Paladin (Protection): a wall of tower shields. Alliance: silver on cobalt with a sun-cross.
# Horde: bronze-iron on crimson with a black chevron, a spiked boss and spikes on the rails.
from kit import *
SETS = {
 'a': dict(METAL=[(0, '#07090e'), (.24, '#2b323e'), (.46, '#636e7e'), (.64, '#9eaab8'), (.82, '#dce4ec'), (1, '#ffffff')], FIELD=[(0, '#020716'), (.26, '#0b2352'), (.48, '#17468f'), (.66, '#2f74cf'), (.84, '#86bdf8'), (1, '#eaf5ff')],
           TRIM=[(0, '#180b02'), (.24, '#543409'), (.46, '#9a6f1c'), (.64, '#d2a53e'), (.82, '#f7da86'), (1, '#fffadf')], GEM=[(0, '#04143a'), (.25, '#0d3f94'), (.45, '#1f7fe0'), (.62, '#5cc0ff'), (.8, '#b8ecff'), (1, '#ffffff')], glow='#58aaff', bounce='#6aa8ff', cool=(1, .96, .88)),
 'h': dict(METAL=[(0, '#0c0605'), (.24, '#35231d'), (.46, '#6d4f42'), (.64, '#a37e6a'), (.82, '#dcbca6'), (1, '#fff1e6')], FIELD=[(0, '#120102'), (.26, '#430507'), (.48, '#7c0d10'), (.66, '#b4201c'), (.84, '#ea6048'), (1, '#ffd2c0')],
           TRIM=[(0, '#030303'), (.24, '#121113'), (.46, '#29272b'), (.64, '#4c484e'), (.82, '#8a8489'), (1, '#e2dcdc')], GEM=[(0, '#3a1400'), (.25, '#934204'), (.45, '#e08a10'), (.62, '#ffc440'), (.8, '#ffeaa0'), (1, '#ffffff')], glow='#ffac30', bounce='#ff5a30', cool=(.84, .97, 1))}
def P_(k, w, h, s): S = SETS[k]; return piece(w, h, s, S['bounce'], S['cool'])
def rails(k):
    S = SETS[k]
    def r(p, x0, x1, vertical=False, corner=False):
        f = both if corner else (swap if vertical else (lambda v: v)); p.metal(f(rect(x0, A, x1, B)), S['FIELD'], bevel=7, depth=.8, grain=.06, graincell=18, wear=.5, spec=.55, gloss=26); p.recess(f(rect(x0, A + 7, x1, B - 7)), .35, 2); lips(p, f, x0, x1, S['METAL'], w=7.5, spec=.4, wear=1)
        for c in range(-128, 768, 128):              # riveted plate bands
            if x0 < c - 24 and c + 24 < x1 and not (corner and c < 250):
                o = [(c - 22, A - 4), (c + 18, A - 4), (c + 24, M), (c + 18, B + 4), (c - 22, B + 4), (c - 16, M)]; p.metal(f(poly(o)), S['METAL'], bevel=5, grain=.07, graincell=14, wear=1, spec=.5); p.metal(f(''.join(circ((c + 1, M + v), 3.1) for v in (-10, 10))), S['TRIM'], bevel=3, grain=.03, spec=.8, outline=1)
                if k == 'h': p.metal(f(poly([(c - 7, M - 6), (c + 15, M), (c - 7, M + 6)])), S['TRIM'], bevel=6, profile='ridge', depth=1.3, grain=.04, spec=.6)
                else: p.metal(f(poly(ngon((c + 2, M), 6, 4))), S['TRIM'], bevel=5, profile='ridge', grain=.03, spec=.6)
    return r
def shield(p, k, c, h, a=0, emblem=True):
    """A tower shield h tall from its middle, its top turned a degrees from up."""
    S = SETS[k]; half = [(0, -1.0), (.34, -.93), (.72, -.98), (.76, -.2), (.74, .34), (.56, .72), (.26, .96), (0, 1.12)] if k == 'a' else [(0, -.92), (.30, -.80), (.84, -1.10), (.74, -.42), (.80, .30), (.50, .66), (.30, .74), (0, 1.20)]
    t = math.radians(a); R = lambda pts: [(c[0] + (x*math.cos(t) - y*math.sin(t))*h, c[1] + (x*math.sin(t) + y*math.cos(t))*h) for x, y in pts]
    full = lambda s, dy=0: R([(x*s, y*s + dy) for x, y in half] + [(-x*s, y*s + dy) for x, y in half[::-1][1:-1]]); p.metal(poly(full(1)), S['METAL'], bevel=h*.15, grain=.06, graincell=14, wear=1, spec=.5, gloss=32); p.metal(poly(full(.79)), S['FIELD'], bevel=h*.42, depth=.38, grain=.07, graincell=16, wear=.5, spec=.5, gloss=22, sh=SOFT)
    if emblem and k == 'a':
        arm = lambda L, b: [(-.06, 0), (-b, -L), (0, -L*.88), (b, -L), (.06, 0)]; rt = lambda pts, q: [(x*math.cos(q) - y*math.sin(q), x*math.sin(q) + y*math.cos(q)) for x, y in pts]
        p.metal(poly(R([(x, y - .04) for x, y in arm(.56, .17)])) + poly(R([(x, y - .04) for x, y in rt(arm(.42, .15), math.pi/2)])) + poly(R([(x, y - .04) for x, y in rt(arm(.42, .15), -math.pi/2)])) + poly(R([(x, y - .04) for x, y in rt(arm(.72, .17), math.pi)])), S['TRIM'], bevel=h*.09, grain=.05, wear=.9, spec=.55, sh=SOFT)
        cc = R([(0, -.04)])[0]; p.metal(star(cc, 8, h*.05, h*.27, .3, t + math.pi/8, 1), S['TRIM'], bevel=h*.06, profile='ridge', grain=.04, spec=.5); p.metal(circ(cc, h*.19), S['METAL'], bevel=h*.05, grain=.04, spec=.7); p.gem(ngon(cc, h*.135, 8, .39), S['GEM'], glow=S['glow'], seed=4)
    elif emblem:
        for dy in (.10, .42): p.metal(poly(R([(0, -.42 + dy), (.60, .0 + dy), (.60, .20 + dy), (0, -.20 + dy), (-.60, .20 + dy), (-.60, .0 + dy)])), S['TRIM'], bevel=h*.07, grain=.10, graincell=8, wear=1, spec=.5, sh=SOFT)
        cc = R([(0, -.06)])[0]; p.metal(star(cc, 8, h*.14, h*.40, .24, t, .72), S['METAL'], bevel=h*.06, profile='ridge', grain=.05, wear=1, spec=.5); p.metal(circ(cc, h*.23), S['METAL'], bevel=h*.06, grain=.05, wear=1, spec=.6); p.gem(ngon(cc, h*.155, 8, .39), S['GEM'], glow=S['glow'], seed=4)
    for x, y in ((.60, -.84), (-.60, -.84), (.645, .28), (-.645, .28), (0, .98)): p.metal(circ(R([(x, y)])[0], max(1.6, h*.042)), S['TRIM'], bevel=3, grain=.02, spec=.8, outline=.9, sh=dict(amt=.5, soft=1, dx=.5, dy=.8))
def BR(k): return (lambda e: [(88, A-6-e), (136, A-6-e), (150, M-8-e*.6), (172+e*1.5, M), (150, M+8+e*.6), (136, B+6+e), (88, B+6+e)]) if k == 'a' else (lambda e: [(88, A-6-e), (126, A-6-e), (148, A-15-e), (143, M-8-e*.3), (174+e*1.5, M), (143, M+8+e*.3), (148, B+15+e), (126, B+6+e), (88, B+6+e)])
def corner(k):
    S = SETS[k]; p = P_(k, 256, 256, 11); c = (88, 88)
    for x, h in ((212, 15), (186, 23), (159, 31), (131, 39)):
        if k == 'a':   # a row of shield tops standing behind the rail
            g = f'<path d="M{x-15} {A+6} L{x-15} {A-h*.72} L{x-7} {A-h*.90} L{x} {A-h} L{x+7} {A-h*.90} L{x+15} {A-h*.72} L{x+15} {A+6}Z"/>'; i = f'<path d="M{x-9.5} {A+6} L{x-9.5} {A-h*.56} L{x} {A-h*.76} L{x+9.5} {A-h*.56} L{x+9.5} {A+6}Z"/>'
            p.metal(both(g), S['METAL'], bevel=5, grain=.06, wear=1, spec=.5); p.metal(both(i), S['FIELD'], bevel=5, depth=.6, grain=.06, spec=.5, sh=SOFT)
        else: p.metal(both(poly([(x - 14, A + 6), (x - 10, A - h*.35), (x + 7, A - h*1.28), (x + 9, A - h*.30), (x + 14, A + 6)])), S['METAL'], bevel=9, profile='ridge', depth=1.1, grain=.08, wear=1, spec=.5)
    n = [(-135, 62), (-112, 74), (-158, 74), (-92, 62), (-178, 62)]
    for a, L in n: blade(p, *c, a, L + (14 if k == 'h' else 4), 8.5 if k == 'h' else 7, S['METAL'] if k == 'h' else S['TRIM'], fuller=False, shape=[(0, .8), (.45, 1), (1, 0)])
    rails(k)(p, 70, 330, corner=True); brace(p, BR(k), S['METAL'], S['FIELD']); p.gem(ngon((141, M), 7, 4), S['GEM'], glow=S['glow'], seed=3); p.gem(ngon((M, 141), 7, 4), S['GEM'], glow=S['glow'], seed=3)
    shield(p, k, (80, 80), 56, -45); return p.finish()
SEAT = lambda k, W, y, x, d=25: (lambda e: [(W/2, y-16-e), (x-92, y-15-e), (x-60, y-9-e), (x-44, y-12-e), (x-26, y-5-e), (x+e*1.7, y), (x-26, y+5+e), (x-44, y+12+e), (x-60, y+9+e), (x-92, y+15+e), (W/2, y+d+e)]) if k == 'a' else (lambda e: [(W/2, y-15-e), (x-104, y-14-e), (x-80, y-24-e), (x-74, y-9-e), (x-48, y-14-e), (x-42, y-5-e), (x+e*1.7, y), (x-42, y+5+e), (x-48, y+14+e), (x-74, y+9+e), (x-80, y+24+e), (x-104, y+14+e), (W/2, y+d+e)])
def top(k):
    S = SETS[k]; W, H = 512, 256; p = P_(k, W, H, 31); Y = 178
    if k == 'a': p.metal(star((256, 104), 24, 40, 103, .125, math.pi/2, .80), S['TRIM'], bevel=6, profile='ridge', depth=1.2, grain=.05, wear=.9, spec=.5)
    else:
        for a, L in ((0, 102), (20, 104), (40, 104), (60, 100)):
            for s in ((1, -1) if a else (1,)): blade(p, 256, 110, -90 + s*a, L, 11, S['METAL'], fuller=False, shape=[(0, .8), (.45, 1), (1, 0)])
    for d, h, a in ((122, 44, 13), (68, 57, 7)):              # the wall, outermost first
        for s in (1, -1): shield(p, k, (256 + s*d, 176 - h*.84), h, s*a)
    saddle(p, W, SEAT(k, W, Y, 452), S['METAL'], S['FIELD'])
    for s in (1, -1):
        for d in (104, 140): p.gem(ngon((256 + s*d, Y), 7, 4), S['GEM'], glow=S['glow'], seed=d)
    shield(p, k, (256, 122), 80); return p.finish()
def bottom(k):
    S = SETS[k]; W, H = 320, 128; p = P_(k, W, H, 51); y = 46
    for s in (1, -1):
        for a, L in ((32, 62), (58, 56)): blade(p, 160, y + 4, 90 - s*a, L + (10 if k == 'h' else 0), 8, S['METAL'] if k == 'h' else S['TRIM'], fuller=False, shape=[(0, .8), (.45, 1), (1, 0)])
    saddle(p, W, SEAT(k, W, y, 276, 17), S['METAL'], S['FIELD'])
    for q in (218, 102): p.gem(ngon((q, y), 7, 4), S['GEM'], glow=S['glow'], seed=q)
    shield(p, k, (160, y + 8), 44); return p.finish()
def edge_h(k): return edge_piece(rails(k), False, seed=71, bounce=SETS[k]['bounce'])
def edge_v(k): return edge_piece(rails(k), True, seed=72, bounce=SETS[k]['bounce'])
