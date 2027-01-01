# Hunter (Beast Mastery): the same carved yew, trimmed in bone; claws, tusks, a ruff of fur, and a great paw.
from kit import *
WOOD = [(0, '#0f0502'), (.24, '#341808'), (.46, '#613414'), (.64, '#8f5a2a'), (.82, '#c49058'), (1, '#f2d4a8')]
BONE = [(0, '#1e1208'), (.24, '#604a2e'), (.46, '#a0845c'), (.64, '#d0b98e'), (.82, '#f2e5c6'), (1, '#ffffff')]
CLAW = [(0, '#070505'), (.24, '#231b18'), (.46, '#4b3d36'), (.64, '#7f6c60'), (.82, '#c2b0a0'), (1, '#fff8ee')]
FURD = [(0, '#0c0502'), (.26, '#311606'), (.48, '#5f3010'), (.66, '#8f5422'), (.84, '#c88a4a'), (1, '#f4cf98')]; FURL = [(0, '#2a1204'), (.26, '#70400f'), (.48, '#b27428'), (.66, '#dfa850'), (.84, '#f8dc98'), (1, '#fffbe8')]
AMB = [(0, '#3a1400'), (.25, '#934204'), (.45, '#e08a10'), (.62, '#ffc440'), (.8, '#ffeaa0'), (1, '#ffffff')]; G = '#ffae3c'
P_ = lambda w, h, s: piece(w, h, s, '#e09a3c', (.90, .96, 1.0)); H_ = variant('hunter', WOOD=WOOD, BRONZE=BONE, EMER=AMB)
def fur(p, c, r0, r1, a0, a1, n, stops, seed=0, sq=1.0):
    rng = np.random.default_rng(seed); g = ''
    for i in range(n): a = a0 + (a1 - a0)*(i + rng.uniform(-.3, .3))/(n - 1); L = (r1 - r0)*rng.uniform(.84, 1.04); q = at(*c, a)(r0); b = .55*math.copysign(1, i - n/2 + .01) + rng.uniform(-.35, .35); g += poly(limb(coil(*q, a + rng.uniform(-8, 8), L, b, b, 1, 16), lambda t: 8.2*(1 - t)**.62*(.7 + .5*math.sin(math.pi*t)) + .2))
    p.metal(g, stops, bevel=7, profile='ridge', depth=.9, grain=.06, graincell=6, wear=.9, spec=.10, outline=1.5, streak=(16, 1.5, .9, .4, 'xy'))
def paw(p, c, k, stops=AMB):
    T = lambda d: f'<g transform="translate({c[0]} {c[1]}) scale({k})">{d}</g>'; E_ = lambda x, y, a, b, r: f'<ellipse cx="{x}" cy="{y}" rx="{a}" ry="{b}" transform="rotate({r} {x} {y})"/>'
    pad = '<path d="M0 -2 C12 -2 16 8 24 14 C34 22 28 36 16 35 C8 34 5 31 0 31 C-5 31 -8 34 -16 35 C-28 36 -34 22 -24 14 C-16 8 -12 -2 0 -2Z"/>'; toes = E_(-29, -3, 7.6, 11, -28) + E_(-11, -19, 8, 12.5, -9) + E_(11, -19, 8, 12.5, 9) + E_(29, -3, 7.6, 11, 28)
    g = T(pad + toes); p.rgb *= (1 - blur(p.mask(g), 1.6*SS)*.7)[..., None]; glowshape(p, g, stops, G, bloom=7*k, hot=3.2*k)
def medal(p, c, R_): p.metal(circ(c, R_), BONE, bevel=R_*.15, grain=.10, wear=1, spec=.45); p.metal(circ(c, R_*.82), WOOD, bevel=4, grain=.06, wear=.8, spec=.25, sh=SOFT, streak=(34, 3, 1.6, .5, 'x'), tint=lambda s, col, L, d: col*.62)
BR = lambda e: [(88, A-5-e), (130, A-5-e), (143, A-1-e), (158, M-4-e*.6), (172+e*1.5, M), (158, M+4+e*.6), (143, B+1+e), (130, B+5+e), (88, B+5+e)]
def corner():
    p = P_(256, 256, 11); c = (88, 88); fur(p, c, 28, 86, -212, -58, 23, FURD, 3); fur(p, c, 26, 70, -208, -62, 20, FURD, 4); fur(p, c, 24, 56, -206, -64, 18, FURL, 5)
    for x, L, w in ((212, 32, 7), (188, 44, 8.5), (162, 56, 10)): horn(p, coil(x, A + 5, -76, L, .9, 1.1, 1, 40), w, CLAW, 0); horn(p, coil(A + 5, x, 166, L, -.9, -1.1, 1, 40), w, CLAW, 0)
    for s in (1, -1): horn(p, coil(*at(*c, -135 + s*34)(24), -135 + s*40, 78, -s*1.0, -s*1.5, 1, 60), 12, BONE, 9)
    H_.rails(p, 70, 330, corner=True); brace(p, BR, BONE, WOOD, ki=dict(streak=(40, 3, 1.5, .45, 'xy'))); p.gem(ngon((140, M), 6.5, 6), AMB, glow=G, seed=3); p.gem(ngon((M, 140), 6.5, 6), AMB, glow=G, seed=3); medal(p, c, 38); paw(p, (88, 84), .60); return p.finish()
SEAT = lambda W, y, x, d=25: (lambda e: [(W/2, y-14-e), (x-112, y-13-e), (x-80, y-9-e), (x-58, y-12-e), (x-34, y-5-e), (x+e*1.7, y), (x-34, y+5+e), (x-58, y+12+e), (x-80, y+9+e), (x-112, y+15+e), (W/2, y+d+e)])
def top():
    W, H = 512, 256; c = (256, 128); p = P_(W, H, 31); Y = 178; fur(p, c, 46, 122, -200, 20, 37, FURD, 7); fur(p, c, 44, 102, -198, 18, 33, FURD, 8); fur(p, c, 42, 82, -196, 16, 31, FURL, 9)
    for s in (1, -1): q = lambda x, y: (256 + s*(x - 256), y); horn(p, chain((q(318, 172), q(366, 178), q(412, 150), q(408, 108)), (q(408, 108), q(406, 84), q(392, 64), q(372, 54))), 18, BONE, 12)
    for s in (1, -1): horn(p, coil(256 + s*146, Y - 2, -90 + s*42, 52, -s*1.0, -s*1.2, 1, 40), 10, CLAW, 0)
    saddle(p, W, SEAT(W, Y, 452), BONE, WOOD, ki=dict(streak=(50, 3, 1.6, .45, 'x')))
    for s in (1, -1):
        for d in (92, 138): p.gem(ngon((256 + s*d, Y), 7, 6), AMB, glow=G, seed=d)
    medal(p, c, 60); paw(p, (256, 122), 1.08); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46; fur(p, (160, y), 24, 74, 10, 170, 20, FURD, 3); fur(p, (160, y), 22, 56, 14, 166, 17, FURL, 5)
    for s in (1, -1): horn(p, coil(160 + s*30, y + 6, 90 - s*34, 72, s*1.1, s*1.4, 1, 50), 10, BONE, 8)
    saddle(p, W, SEAT(W, y, 276, 17), BONE, WOOD, ki=dict(streak=(50, 3, 1.6, .45, 'x'))); medal(p, (160, y), 31); paw(p, (160, y - 3), .50); return p.finish()
edge_h, edge_v = edges(H_.rails, '#e09a3c')
