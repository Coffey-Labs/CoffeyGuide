# Druid (Feral): the roots scored by claws, leaves turned to autumn, fur at the corners and a cat's eye that follows you.
from kit import *; from beast import fur
BARK = [(0, '#0b0401'), (.24, '#341606'), (.46, '#663212'), (.64, '#985a28'), (.82, '#cf985a'), (1, '#f8dcae')]
LEAF = [(0, '#0e0f02'), (.24, '#34380a'), (.46, '#626a18'), (.64, '#969c30'), (.82, '#d0d268'), (1, '#fbffd0')]; FRESH = [(0, '#1e1002'), (.24, '#664008'), (.46, '#b07a14'), (.64, '#e0ac30'), (.82, '#fadc78'), (1, '#fffbe0')]; RUST = [(0, '#210802'), (.24, '#692307'), (.46, '#b4500f'), (.64, '#ea8a28'), (.82, '#ffc76c'), (1, '#fff2cc')]
CLAW = [(0, '#0a0806'), (.24, '#332a22'), (.46, '#6c5e50'), (.64, '#a8987f'), (.82, '#e2d4b8'), (1, '#ffffff')]; FURD = [(0, '#040305'), (.26, '#151218'), (.48, '#2e2833'), (.66, '#4f4756'), (.84, '#847a8a'), (1, '#d8cedc')]; FURL = [(0, '#0a080c'), (.26, '#28222d'), (.48, '#4b424f'), (.66, '#766b78'), (.84, '#b2a7b2'), (1, '#f8f0f4')]
AMB = [(0, '#3a0e00'), (.25, '#963404'), (.45, '#ea780c'), (.62, '#ffb02a'), (.8, '#ffe28a'), (1, '#ffffff')]; G = '#ff9420'
P_ = lambda w, h, s: piece(w, h, s, '#f0a030', (.88, .96, 1.0)); D = variant('druid', BARK=BARK, LEAF=LEAF, FRESH=FRESH, RUST=RUST, BONE=CLAW, SEED=AMB, G=G)
def slashes(p, spots, L, w, lean=.45, n=3, gap=11):
    """Claw marks: raked open, and lit from inside."""
    g = ''
    for x, y, a in spots:
        q = at(x, y, a)
        for i in range(n): o = (i - (n - 1)/2)*gap; l = L*(1 if i == (n - 1)//2 else .78); g += poly(limb([q(-l/2, o - l*lean*.18), q(0, o + l*.03), q(l/2, o + l*lean*.18)], lambda t: w*math.sin(math.pi*min(1, t*.92 + .05))**.7 + .2))
    m = p.mask(g); p.rgb *= (1 - blur(m, 1.5*SS)*.85)[..., None]; glowshape(p, g, AMB, G, bloom=5, hot=1.1, k=1)
def rails(p, x0, x1, vertical=False, corner=False):
    D.rails(p, x0, x1, vertical, corner)
    if not corner: slashes(p, [((c, M, -62) if not vertical else (M, c, -28)) for c in range(-64, 768, 128) if x0 < c < x1], 34, 2.5, n=3, gap=9)
def eye(p, c, R):
    X, Y = p.grid(); u, v = (X - c[0])/R, (Y - c[1])/R; r = np.hypot(u, v); m = np.clip((1 - r)*R*SS, 0, 1); p.shadow(m, dx=1, dy=2, soft=2, amt=.8); p.glow *= (1 - .9*m)[..., None]; th = np.arctan2(v, u); n = fbm(X.shape, 3*SS, 3, 5); z = np.sqrt(np.clip(1 - r*r, 0, 1)); fib = .5 + .5*np.sin(th*46 + n*7)
    p.over(ramp(np.clip(.66 - .50*r**2.2 + .16*(fib - .5) + .14*np.clip(v, 0, 1), .06, .95), AMB), m); gr = np.exp(-((r - .36)/.16)**2); p.over(rgb('#a8d030'), gr*m*.45); sl = np.clip((.17*np.sqrt(np.clip(1 - (v/.84)**2, 0, 1)) - np.abs(u))*R*SS*.9, 0, 1)*(np.abs(v) < .84); p.over(rgb('#080301'), sl*m); p.emit(m*.55, G, .6, bloom=R*.26, add=False)
    p.rgb *= (1 - m*smooth((r - .78)/.22)*.72)[..., None]; hl = np.exp(-(((u + .36)/.17)**2 + ((v + .44)/.13)**2)) + .5*np.exp(-(((u - .34)/.08)**2 + ((v - .42)/.08)**2)); p.over(np.ones(3, np.float32), np.clip(hl, 0, 1)*m*.92)
def claw(p, x, y, a, L, w, b): horn(p, coil(x, y, a, L, b*.7, b*1.5, 1, 50), w, CLAW, 0, pw=.75, spec=.7, gloss=36)
def corner():
    p = P_(256, 256, 11); c = (88, 88)
    for i, (x, a, L) in enumerate(((214, -24, 30), (196, -58, 30), (178, -28, 38))): st = (LEAF, RUST, FRESH)[i]; leafy(p, x, A + 6, a, L, L*.25, st, .5); leafy(p, A + 6, x, 90 - a, L, L*.25, st, -.5)
    fur(p, c, 28, 82, -214, -56, 23, FURD, 3); fur(p, c, 26, 62, -210, -60, 20, FURL, 5)
    for x, L, w in ((160, 46, 8.5), (134, 62, 10.5)): claw(p, x, A + 5, -78, L, w, .9); claw(p, A + 5, x, 168, L, w, -.9)
    for a, L, b in ((-135, 92, 0), (-110, 66, .7), (-160, 66, -.7)): claw(p, *at(*c, a)(22), a, L, 11.5, b)
    rails(p, 84, 330, corner=True); p.metal(both(poly(limb(bez([(92, M - 3), (120, A - 3), (146, B + 5), (176, M)], 40), lambda t: 8*(1 - t)**.5 + .6))), BARK, bevel=7, grain=.16, graincell=7, wear=1, spec=.25, streak=(26, 3, 1.8, .4, 'xy')); D.knot(p, c, 38, False); eye(p, c, 24); return p.finish()
def top():
    W, H = 512, 256; c = (256, 132); p = P_(W, H, 31); Y = 176; S = lambda g: sym(g, W)
    for i, (x, a, L) in enumerate(((424, -14, 40), (404, -44, 40), (384, -18, 48))):
        for s in (1, -1): leafy(p, 256 + s*(x - 256), Y - 4, a if s > 0 else 180 - a, L, L*.25, (LEAF, RUST, FRESH)[i], .45*s)
    for s in (1, -1): q = lambda x, y: (256 + s*x, y); p.metal(poly(list(chain((q(14, 92), q(20, 50), q(34, 26), q(58, 6)), (q(58, 6), q(70, 34), q(78, 62), q(72, 104))))), FURD, bevel=12, grain=.10, graincell=7, wear=.9, spec=.15, streak=(3, 20, 1.2, .4, 'x')); p.metal(poly(list(chain((q(30, 88), q(34, 58), q(42, 40), q(56, 26)), (q(56, 26), q(64, 46), q(66, 66), q(60, 94))))), RUST, bevel=14, depth=.5, grain=.08, graincell=7, wear=.6, spec=.1, sh=SOFT, tint=lambda s, col, L, d: ramp(L*.72, RUST))      # ears
    fur(p, c, 44, 104, -206, 26, 36, FURD, 7); fur(p, c, 42, 84, -204, 24, 32, FURL, 9)
    for s in (1, -1):
        for x, L, w, a in ((146, 60, 10, 36), (116, 84, 12.5, 30), (84, 100, 14, 24)): claw(p, 256 + s*x, Y + 4, -90 + s*a, L, w, -s*.95)
    for ph in (0, math.pi): x = np.arange(0, 197, 4.0); p.metal(S(poly(limb(np.stack([256 + x, Y + 2 + 9*np.sin(x/196*math.pi*4 + ph)*(1 - x/230)], 1), lambda t: 9*(1 - t)**.55 + .6))), BARK, bevel=8, grain=.16, graincell=7, wear=1, spec=.25, streak=(34, 3, 2.2, .42, 'x'), outline=1.8)
    D.knot(p, c, 57, False); eye(p, c, 38); return p.finish()
def bottom():
    W, H = 320, 128; p = P_(W, H, 51); y = 46; S = lambda g: sym(g, W); fur(p, (160, y), 22, 62, 8, 172, 20, FURD, 3)
    for a, L, b in ((90, 62, 0), (60, 58, .7), (120, 58, -.7)): claw(p, *at(160, y, a)(18), a, L, 9.5, b)
    for ph in (0, math.pi): x = np.arange(0, 113, 4.0); p.metal(S(poly(limb(np.stack([160 + x, y + 8*np.sin(x/112*math.pi*2.5 + ph)*(1 - x/130)], 1), lambda t: 8*(1 - t)**.55 + .6))), BARK, bevel=7, grain=.16, graincell=7, wear=1, spec=.25, streak=(34, 3, 2.0, .42, 'x'))
    D.knot(p, (160, y), 31, False); eye(p, (160, y), 19.5); return p.finish()
edge_h, edge_v = edges(rails, '#f0a030')
