# The direction arrow for every talent tree, in its frame's own metal. Drawn pointing up, lit from its
# tip and evenly left and right, since the game turns it to any angle. Everything stays inside a
# circle 120 units round the middle, so nothing is cut off as it turns.
from kit import *
C = (128, 128); T = 256
_L = {}
def look(name):
    if name not in _L: _L[name] = __import__(name)
    return _L[name]
def start(name, seed=11, k=None):
    """A canvas in a look's reflected light, its key light moved to the arrow's tip."""
    L = look(name); p = Piece(T, T, seed=seed, bounce='#ff5a10') if name == 'fire' else (L.P_(k, T, T, seed) if k else L.P_(T, T, seed))
    key = np.array((0, -.76, .58), np.float32); p.key = key / np.linalg.norm(key); cast = p.shadow
    p.shadow = lambda m, dx=0, dy=0, soft=3, amt=.75, outside=.55: cast(m, 0, 0, soft, amt, outside); return L, p
def full(right): return poly(right + [(T - x, y) for x, y in right[::-1]])
def dart(tip, wing, notch, out=(.30, .55), back=(.5, .25)):
    """An arrowhead: tip, barbs at wing, notch behind. out and back bow its two edges (along, outward)."""
    t, w, n = np.array((128., tip)), np.array(wing, float), np.array((128., notch)); d = w - t; nr = np.array((-d[1], d[0])) / np.hypot(*d); q = -nr if nr[0] < 0 else nr
    a = bez([t, t + d*out[0] + q*out[1]*20, w], 30); e = n - w; b = bez([w, w + e*back[0] + np.array((0, -1.))*back[1]*40, n], 20); return full([tuple(v) for v in np.vstack([a, b[1:]])])
def inset(p, g, e): m = p.mask(g) if isinstance(g, str) else g; d = inner_distance(m, (e + 2)*SS); return np.clip(d - e*SS + .5, 0, 1) * m
def plate(p, g, outer, inner, e=8, ko={}, ki={}):
    """A rimmed plate: outer metal, and inner set into it."""
    m, _ = p.metal(g, outer, **{**dict(bevel=e*.9, grain=.07, wear=.95, gloss=34, spec=.55), **ko}); p.metal(inset(p, m, e), inner, **{**dict(bevel=15, depth=.75, profile='ridge', grain=.12, graincell=13, wear=.9, spec=.4, sh=SOFT), **ki}); return m
def two(f):
    for s in (1, -1): f(s)
def stud(p, c, r, rim, gem, G, n=8): p.metal(circ(c, r), rim, bevel=r*.3, grain=.06, wear=1, spec=.6); p.gem(ngon(c, r*.68, n, .39), gem, glow=G, seed=5)
def grip(p, y0, y1, w, stops, cap):
    p.metal(full([(128, y0), (128 + w, y0), (128 + w*.85, y1), (128, y1)]), stops, bevel=w, grain=.2, graincell=5, wear=.9, spec=.3); p.metal(''.join(rect(128 - w - 1, y, 128 + w + 1, y + 3.4) for y in np.arange(y0 + 5, y1 - 4, 9)), stops, bevel=1.7, grain=.05, outline=.8); p.metal(circ((128, y1), w*1.25), cap, bevel=w, grain=.05, spec=.8)

# ---- Warrior
def warrior_1():
    L, p = start('warrior'); grip(p, 176, 232, 7, L.LEATHER, L.BRASS)
    two(lambda s: axe(p, 128 + s*2, 140, -90 + s*58, 1.16, L.STEEL, L.BLOOD)); blade(p, 128, 168, -90, 154, 25, L.STEEL); L.shield(p, (128, 154), 31); return p
def warrior_2():
    L, p = start('fury'); two(lambda s: blade(p, 128 + s*16, 150, 90 - s*34, 84, 13, L.STEEL, L.RED, .6)); right = [(128, 10), (150, 66), (164, 78), (160, 88), (186, 122), (180, 132), (218, 178), (176, 166), (156, 176), (146, 166), (128, 178)]
    m, _ = p.metal(full(right), L.STEEL, bevel=24, profile='ridge', depth=1.0, grain=.12, graincell=12, wear=1, spec=.5, gloss=30); edge = np.clip(m - inset(p, m, 9), 0, 1); n = fbm(m.shape, 14*SS, 3, 9); X, Y = p.grid(); k = np.clip((n - .47)*9, 0, 1)*edge + np.clip((70 - Y)/26, 0, 1)*m*.9
    p.over(ramp(.36 + .30*n, L.RED), np.clip(k, 0, .92)); p.emit(p.mask(''.join(poly(limb(jag(*q, 5, 5, i + 3), lambda t: 2.8*(1 - t) + .5)) for i, q in enumerate(((128, 116, 128, 52), (142, 124, 176, 150), (114, 124, 80, 150))))), ramp(np.full(m.shape, .55, np.float32), L.HOT), 1, bloom=6); L.heart(p, (128, 136), 25); return p
def warrior_3():
    L, p = start('wprot'); blade(p, 128, 120, -90, 110, 17, L.STEEL)
    for y, st in ((62, L.STEEL), (36, L.BRASS), (10, L.STEEL)): p.metal(full([(128, 32 + y), (140, 42 + y), (214 - y*.25, 126 + y), (204 - y*.25, 164 + y*.75), (128, 92 + y)]), st, bevel=9, grain=.08, graincell=14, wear=1, spec=.5); two(lambda s: studs(p, [(128 + s*(62 - y*.2), 118 + y)], 4, L.BRASS if st is L.STEEL else L.STEEL))
    round_boss(p, (128, 118), 29, L.STEEL, L.HIDE, L.BRASS); return p
# ---- Paladin
def paladin_1():
    L, p = start('holy'); p.metal(star((128, 140), 20, 34, 98, .15, -math.pi/2, .72), L.GOLD, bevel=7, profile='ridge', depth=1.25, grain=.05, wear=.9, spec=.45)
    plate(p, dart(10, (212, 196), 168, (.3, .2), (.5, .5)), L.GOLD, L.IVORY, 9, ki=dict(grain=.05, spec=.4, bounce=.12)); L.medal(p, (128, 138), 31); p.gem(ngon((128, 138), 16, 10, .3), L.SUN, glow='#ffd060', seed=5); return p
def tower(k):
    L, p = start('prot', k=k); S = L.SETS[k]; two(lambda s: blade(p, 128 + s*18, 150, 90 - s*30, 88, 13, S['METAL'])); two(lambda s: blade(p, 128 + s*26, 146, 90 - s*56, 82, 12, S['METAL']))
    plate(p, dart(10, (208, 182) if k == 'a' else (214, 192), 158 if k == 'a' else 150, (.3, .5), (.5, .5)), S['METAL'], S['FIELD'], 10, ki=dict(grain=.07, spec=.5)); L.shield(p, k, (128, 132), 42, 0); return p
def paladin_2(): return tower('a')
def paladin_2_horde(): return tower('h')
def paladin_3():
    L, p = start('ret')
    for a, l, w, st in ((62, 92, 13, L.GOLD), (44, 98, 13, L.GOLD), (26, 98, 12, L.GOLD), (54, 70, 11, L.PALE), (34, 74, 11, L.PALE)): two(lambda s: L.plume(p, 128 + s*12, 120, 90 - s*a, l, w, st, .5*s))
    grip(p, 168, 224, 6.5, L.CRIM, L.GOLD); blade(p, 128, 136, -90, 126, 21, L.STEEL); p.metal(full([(128, 112), (150, 120), (196, 106), (190, 126), (152, 142), (128, 150)]), L.GOLD, bevel=7, grain=.06, wear=1, spec=.5); stud(p, (128, 130), 18, L.GOLD, L.SUN, L.G); return p
# ---- Hunter
def hunter_1():
    L, p = start('beast'); L.fur(p, (128, 150), 26, 84, 8, 172, 21, L.FURD, 3); L.fur(p, (128, 150), 24, 64, 14, 166, 17, L.FURL, 5)
    two(lambda s: horn(p, coil(128 + s*26, 128, 90 - s*62, 100, s*.7, s*.9, 1, 50), 14, L.CLAW, 9)); plate(p, dart(10, (194, 176), 160, (.35, .9), (.5, .3)), L.BONE, L.WOOD, 9, ki=dict(streak=(30, 3, 1.4, .45, 'y')))
    L.paw(p, (128, 128), .92); return p
def hunter_2():
    L, p = start('hunter')
    for i, (y, a, l) in enumerate(((168, 36, 58), (184, 34, 54), (200, 30, 44))): two(lambda s: feather(p, 128 + s*3, y, 90 - s*a, l, 11, L.CREAM, L.BAND, i*2 + (s > 0)))
    p.metal(rect(123, 60, 133, 236), L.WOOD, bevel=5, grain=.05, spec=.4, streak=(40, 2, 1, .4, 'y')); p.metal(full([(128, 10), (152, 62), (198, 146), (184, 148), (146, 116), (140, 132), (128, 132)]), L.STEEL, bevel=19, profile='ridge', depth=1.05, grain=.07, wear=1, spec=.6)
    p.metal(full([(128, 88), (146, 110), (140, 142), (128, 150)]), L.BRONZE, bevel=6, grain=.06, wear=1, spec=.5); stud(p, (128, 118), 15, L.BRONZE, L.EMER, L.G); p.metal(''.join(rect(119, y, 137, y + 5) for y in (150, 157, 164)), L.SINEW, bevel=2.4, grain=.08, graincell=3, outline=1); return p
def hunter_3():
    L, p = start('survival'); two(lambda s: L.jaw(p, (128, 138), 62, 90 - s*84, 90 - s*14, 5, 20, 8)); two(lambda s: leafy(p, 128 + s*8, 168, 90 - s*34, 62, 15, L.LEAF, .4*s, 3)); p.metal(rect(121, 120, 135, 234), L.WOOD, bevel=7, grain=.08, spec=.25, streak=(30, 2, 1, .4, 'y'))
    blade(p, 128, 158, -90, 148, 40, L.IRON, shape=[(0, .22), (.10, .50), (.26, 1), (.56, .66), (1, 0)]); p.metal(''.join(rect(117, y, 139, y + 5.5) for y in (156, 164, 172)), look('hunter').SINEW, bevel=2.6, grain=.08, graincell=3, outline=1); stud(p, (128, 122), 15, L.RUSTY, L.VIPER, L.G, 6); return p
# ---- Rogue
def rogue_1():
    L, p = start('rogue')
    for a, l in ((50, 88), (28, 92)): two(lambda s: blade(p, 128 + s*6, 140, 90 - s*a, l, 10, L.DARK, L.VENOM, .42))
    grip(p, 150, 226, 7, L.GRIP, L.BRASS); blade(p, 128, 148, -90, 136, 27, L.DARK, L.VENOM, .46); p.metal(full([(128, 128), (150, 138), (198, 112), (190, 140), (152, 162), (128, 166)]), L.BRASS, bevel=7, grain=.08, wear=.9, spec=.6); stud(p, (128, 146), 17, L.DARK, L.VENOM, L.G); return p
def rogue_2():
    L, p = start('combat'); two(lambda s: L.cutlass(p, 128 + s*62, 192, -90 - s*32, 176, 17, s*.30)); plate(p, dart(70, (184, 170), 150, (.3, .1), (.5, .3)), L.BRASS, L.OX, 7); L.coin(p, (128, 134), 27); return p
def rogue_3():
    L, p = start('subtlety')
    for a, l, w in ((66, 104, 13), (38, 100, 12)): two(lambda s: L.sickle(p, 128 + s*10, 126, 90 - s*a, l, w, s*1.1))
    grip(p, 160, 228, 6, L.GRIP, L.PEWT); p.metal(full([(128, 10), (164, 116), (150, 170), (128, 180)]), L.PEWT, bevel=24, profile='ridge', depth=1.0, grain=.10, wear=1, spec=.55); p.recess(full([(128, 50), (134, 112), (128, 124)]), .7, 1); L.face(p, (128, 128), .60); return p
# ---- Priest
def priest_1():
    L, p = start('disc'); c = (128, 134); m = p.mask(arc(c, 86, 14, 166, 7, .25)); p.emit(m, ramp(np.full(m.shape, .62, np.float32), L.WARD), .95, bloom=9); two(lambda s: p.metal(arc(c, 98, 90 - s*24, 90 - s*74, 5.5, .2), L.SILVER, bevel=5, grain=.05, wear=.9, spec=.6))
    plate(p, dart(10, (204, 186), 158, (.3, .5), (.5, .6)), L.SILVER, L.PEARL, 10, ki=dict(grain=.03, spec=.5, tint=lambda s, col, Lv, d: col*.80)); p.gem([(128, 38), (138, 68), (128, 86), (118, 68)], L.WARD, glow=L.G, seed=3); L.ward(p, c, 29); p.metal(ring_(c, 34, 7), L.GILT, bevel=3.4, grain=.04, wear=.9, spec=.7); return p
def ring_(c, r, w): return f'<path fill-rule="evenodd" d="M{c[0]-r} {c[1]}a{r} {r} 0 1 0 {2*r} 0a{r} {r} 0 1 0 {-2*r} 0ZM{c[0]-r+w} {c[1]}a{r-w} {r-w} 0 1 0 {2*(r-w)} 0a{r-w} {r-w} 0 1 0 {-2*(r-w)} 0Z"/>'
def priest_2():
    L, p = start('hpriest')
    for a, h, w in ((58, 92, 11), (34, 104, 12), (11, 102, 12)): two(lambda s: L.spire(p, 128 + s*14, 142, 90 - s*a, h, w))
    plate(p, dart(10, (200, 176), 154, (.3, .3), (.5, .5)), L.GOLD, L.MARBLE, 8, ki=dict(grain=.05, graincell=14, spec=.35, tint=lambda s, col, Lv, d: col*.86)); L.lit(p, L.lancet(128, 88, 40, 8), 1, 6); two(lambda s: L.lit(p, rot(L.lancet(128 + s*44, 160, 132, 5), -s*6, (128 + s*44, 150)), .9, 4))
    p.metal(circ((128, 128), 31), L.GOLD, bevel=5, grain=.05, wear=.9, spec=.6); L.rose(p, (128, 128), 26); return p
def priest_3():
    L, p = start('shadow')
    for a, w in (((136, 150, 28, 150, .5, 9.0), 13), ((134, 156, 56, 120, .5, 8.0), 12), ((130, 160, 82, 96, .4, 7.0), 10)): L.tent(p, sym(L.arm(*a, w), T), 10); L.suckers(p, coil(*a, 2.2), w, lambda g: sym(g, T), 1)
    plate(p, full([(128, 10), (146, 60), (190, 132), (214, 148), (172, 156), (150, 176), (128, 168)]), L.STEEL, L.OBS, 9, dict(grain=.14, speccol='#e8dcff'), dict(grain=.2, spec=.6)); p.metal(circ((128, 126), 32), L.STEEL, bevel=6, grain=.12, wear=1, spec=.5); L.eye(p, (128, 126), 25); return p
# ---- Shaman
def shaman_1():
    L, p = start('shaman'); rng = lambda s, k: jag(128 + s*k[0], k[1], 128 + s*k[2], k[3], 6, 11, k[4]); bolts(p, [(rng(s, k), 1) for s in (1, -1) for k in ((20, 150, 100, 192, 4), (12, 160, 62, 226, 6), (34, 120, 112, 146, 9))], 4.6, L.BOLT, bloom=7)
    two(lambda s: horn(p, coil(128 + s*24, 118, 90 - s*70, 128, s*1.0, s*2.9, 1, 70), 14, L.HORN, 12)); plate(p, full([(128, 10), (152, 60), (176, 124), (160, 172), (128, 184)]), L.COPPER, L.STONE, 8, ki=dict(grain=.3, graincell=10, profile='round')); L.glyphs(p, [(4, 128, 58), (1, 128, 168)], 1.1); p.metal(circ((128, 116), 30), L.COPPER, bevel=6, grain=.07, wear=1, spec=.55); L.orb(p, (128, 116), 24); return p
def shaman_2():
    L, p = start('enh'); two(lambda s: axe(p, 128 + s*8, 130, -90 + s*72, 1.10, L.STEEL)); two(lambda s: feather(p, 128 + s*10, 176, 90 - s*30, 60, 11, L.BONE, None, 2))
    p.metal(full([(128, 10), (146, 50), (156, 96), (128, 110)]), L.STEEL, bevel=17, profile='ridge', depth=1.05, grain=.07, wear=1, spec=.55); p.metal(full([(128, 78), (162, 84), (160, 96), (128, 92)]), L.COPPER, bevel=4, grain=.06, wear=1, spec=.55); L.totem(p, (128, 148), .80); return p
def shaman_3():
    L, p = start('rshaman')
    for a, w, k in (((140, 190, -8, 150, -.3, -7.5), 17, 1), ((136, 206, 30, 104, -.4, -6.5), 13, 2)): L.wave(p, coil(*a, 2.0), w, 3, k); L.wave(p, [(T - x, y) for x, y in coil(*a, 2.0)], w, 3, k)
    L.droplet(p, (128, 150), 56); two(lambda s: studs(p, [(128 + s*22, 210)], 5, L.SHELL)); return p
# ---- Mage
def mage_1():
    L, p = start('arcane');
    for a in ((48, 104), (24, 106)): two(lambda s: L.missile(p, [(128 + s*(10 + math.sin(math.radians(a[0]))*a[1]*(1 - t)), 140 + math.cos(math.radians(a[0]))*a[1]*(1 - t)) for t in np.linspace(0, 1, 30)], 7))
    plate(p, dart(10, (206, 184), 152, (.3, -.4), (.5, .6)), L.LILAC, L.DEEP, 9, ki=dict(spec=.6)); p.gem([(128, 34), (144, 84), (128, 108), (112, 84)], L.ARC, glow=L.G, seed=4); L.circle(p, (128, 134), 32, 8); return p
def mage_2():
    L, p = start('fire'); f = lambda licks: ''.join(f'<g transform="rotate({180 - a} {x} {y})">{L.lick(x, y, h, 0, w)}</g>' for x, y, a, h, w in licks)
    sets = lambda k: [(128 + s*dx, 150, s*a, h*k, w*k) for s in (1, -1) for dx, a, h, w in ((40, 46, 84, 17), (30, 28, 92, 17), (14, 11, 88, 17))]
    for k, st, b in ((1.0, L.DEEP, 11), (.74, L.MID, 9), (.48, L.HOT, 7)): p.metal(f(sets(k)), st, bevel=b, profile='ridge', depth=1.1, grain=.09, graincell=15, wear=.7, spec=.28, gloss=16, outline=1.5, bounce=.12)
    plate(p, dart(10, (202, 176), 158, (.3, .6), (.5, .5)), L.GOLD, L.IRON, 9, ki=dict(grain=.3)); p.gem([(128, 36), (143, 72), (128, 92), (113, 72)], L.RUBY, glow='#ff6a18', seed=2); p.metal(circ((128, 126), 33), L.GOLD, bevel=6, grain=.08, wear=.9, spec=.55); L.orb(p, (128, 126), 27); return p
def mage_3():
    L, p = start('frost')
    for dx, y, a, l, w in ((44, 158, 128, 70, 12), (22, 160, 150, 72, 12), (62, 148, 104, 52, 10)): two(lambda s: shard(p, 128 + s*dx*.6, y, -90 + s*a, l, w, L.ICE, seed=int(dx) + s, glow='#7fd0ff'))
    for dx, y, a, l, w in ((40, 170, 8, 92, 15), (22, 166, 4, 122, 15)): two(lambda s: shard(p, 128 + s*dx, y, -90 + s*a, l, w, L.ICE, seed=int(dx) + s))
    shard(p, 128, 162, -90, 152, 23, L.ICE, seed=77, skew=.06, glow='#7fd0ff'); L.hexboss(p, (128, 152), 30); p.gem(ngon((128, 152), 15, 6, math.pi/6), L.SAPH, sub=2, glow='#4ab0ff', seed=5); return p
# ---- Warlock
def warlock_1():
    L, p = start('affl')
    for a, w in (((136, 146, 14, 138, .9, 4.6), 9), ((132, 156, 58, 92, .8, 3.6), 8)): L.thorny(p, coil(*a, 1.6), w, 20, 13); L.thorny(p, [(T - x, y) for x, y in coil(*a, 1.6)], w, 20, 13)
    plate(p, dart(10, (196, 172), 150, (.3, -.5), (.5, .6)), L.PEWT, L.IRON, 8, ki=dict(grain=.2)); p.gem([(128, 34), (140, 66), (128, 88), (116, 66)], L.GEM, glow=L.GV, seed=3); L.K.skull(p, (128, 128), .56); return p
def warlock_2():
    L, p = start('warlock'); f = lambda s, k: ''.join(f'<g transform="rotate({180 - s*a} {128 + s*dx} 160)">{L.lick(128 + s*dx, 160, h*k, 0, w*k)}</g>' for dx, a, h, w in ((26, 30, 74, 15), (8, 10, 80, 16)))
    for k, st in ((1, L.FELD), (.62, L.FELH)): p.metal(f(1, k) + f(-1, k), st, bevel=9, profile='ridge', depth=1.1, grain=.09, graincell=15, wear=.7, spec=.28, gloss=16, outline=1.5, bounce=.12)
    two(lambda s: horn(p, coil(128 + s*26, 112, -90 + s*88, 142, s*2.2, s*1.2, 1, 70), 17, L.HORN, 12)); blade(p, 128, 120, -90, 110, 22, L.PEWT); p.gem([(128, 40), (137, 66), (128, 82), (119, 66)], L.GEM, glow=L.G, seed=4); L.skull(p, (128, 132), .68); return p
def warlock_3():
    L, p = start('destro')
    for a, l, w in ((70, 84, 13), (46, 100, 14), (20, 96, 13)): two(lambda s: blade(p, 128 + s*10, 136, 90 - s*a, l, w, L.BRASS, L.FD, .5, fuller=False))
    plate(p, full([(128, 10), (150, 62), (196, 150), (160, 148), (150, 172), (128, 168)]), L.BRASS, L.CHAR, 8, ki=dict(grain=.34, graincell=10)); L.cracks(p, [jag(128, 30, 128, 88, 6, 7, 3), jag(128, 70, 166, 132, 5, 6, 5), jag(128, 70, 90, 132, 5, 6, 7)], 3, 6); L.infernal(p, (128, 132), .44); return p
# ---- Druid
def druid_1():
    L, p = start('balance')
    for i, (a, l) in enumerate(((26, 76), (9, 78))): two(lambda s: leafy(p, 128 + s*8, 156, 90 - s*a, l, l*.20, (L.LEAF, L.FRESH)[i], .4*s, i))
    p.metal(full([(128, 10), (140, 50), (150, 92), (128, 104)]), L.GOLD, bevel=18, profile='ridge', depth=1.05, grain=.05, wear=.9, spec=.55); L.moon(p, (128, 146), 74, 90, .29, 24); L.star8(p, (128, 150), 38); return p
def druid_2():
    L, p = start('feral'); look('beast').fur(p, (128, 150), 26, 82, 6, 174, 21, L.FURD, 3)
    two(lambda s: L.claw(p, 128 + s*50, 176, -90 + s*22, 120, 17, -s*.9)); two(lambda s: L.claw(p, 128 + s*26, 172, -90 + s*10, 146, 18, -s*.45)); horn(p, [(128, 176 - 166*t) for t in np.linspace(0, 1, 50)], 20, L.CLAW, 0, pw=.75, spec=.7, gloss=36)
    p.metal(circ((128, 156), 35), L.BARK, bevel=8, grain=.16, graincell=7, wear=1, spec=.3, streak=(14, 3, 1.6, .4, 'xy')); L.eye(p, (128, 156), 25); return p
def druid_3():
    L, p = start('druid'); two(lambda s: L.antler(p, coil(128 + s*16, 150, 90 - s*56, 104, -s*.9, -s*.9, 1, 50), 7, ((.40, s*42, 30, 4.5, 0), (.66, s*40, 22, 3.6, 0))))
    for i, (y, a, l, w, st) in enumerate(((146, 24, 92, .26, L.LEAF), (132, 42, 98, .25, L.FRESH))): two(lambda s: leafy(p, 128 + s*6, y, 90 - s*a, l, l*w, st, .25*s, i))
    leafy(p, 128, 168, -90, 158, 46, L.LEAF, 0, 9); L.knot(p, (128, 138), 31); return p

def draw(key):
    """The finished arrow, moved and sized so its smallest enclosing circle is the one it turns in."""
    im = globals()[key]().finish(crop=False); a = np.asarray(im)[..., 3] / 255; ys, xs = np.nonzero(a > .2); mid = (im.width - 1) / 2
    far = lambda cy: np.hypot(xs - mid, ys - cy).max(); cy = min(np.arange(mid - 40, mid + 40, .5), key=far); k = min(1.12, 120 / far(cy)); pm = np.asarray(im).astype(np.float32); pm[..., :3] *= pm[..., 3:] / 255
    f = [Image.fromarray(pm[..., i]).transform((T, T), Image.AFFINE, (1/k, 0, mid - 127.5/k, 0, 1/k, cy - 127.5/k), Image.BICUBIC) for i in range(4)]; v = np.stack([np.asarray(c) for c in f], -1); v[..., :3] /= np.maximum(v[..., 3:], 1e-3) / 255
    return Image.fromarray(v.clip(0, 255).round().astype(np.uint8), 'RGBA')
