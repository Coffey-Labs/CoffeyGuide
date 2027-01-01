# Relief renderer: turns vector shapes into lit, beveled, painted-looking metal, stone and gems.
# Shapes are drawn in "units" (corner piece = 256 units); everything here is original geometry.
import io, math, subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import os
SS = int(os.environ.get('SS', 3))  # supersampling

def rgb(h): h = h.lstrip('#'); return np.array([int(h[i:i+2], 16) / 255 for i in (0, 2, 4)], np.float32)
def smooth(t): t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)
def blur(a, s):
    if s <= 0: return a
    # gaussian through three box passes, float precision
    r = max(1, int(round(s * 1.0)))
    def box(x, ax):
        n = 2 * r + 1
        p = np.pad(x, [(r + 1, r) if i == ax else (0, 0) for i in range(x.ndim)], mode='edge')
        c = np.cumsum(p, axis=ax, dtype=np.float64)
        sl = lambda a, b: tuple(slice(a, b) if i == ax else slice(None) for i in range(x.ndim))
        return ((c[sl(n, None)] - c[sl(0, -n)]) / n).astype(np.float32)
    for _ in range(3): a = box(box(a, 0), 1)
    return a

def inner_distance(m, R):
    """Distance (px) from each inside pixel to the shape's edge, exact up to R."""
    R = int(math.ceil(R)); inside = m > 0.5; h, w = m.shape
    big = float(R + 1)
    idx = np.arange(w, dtype=np.float32)[None, :]
    out = np.where(inside, np.nan, idx)
    left = np.where(np.isnan(out), -1e6, out); left = np.maximum.accumulate(left, axis=1)
    right = np.where(np.isnan(out), 1e6, out); right = np.minimum.accumulate(right[:, ::-1], axis=1)[:, ::-1]
    row2 = np.minimum(np.minimum(idx - left, right - idx), big) ** 2
    best = row2.copy()
    for dy in range(1, R + 1):
        d2 = dy * dy
        best[dy:] = np.minimum(best[dy:], row2[:-dy] + d2)
        best[:-dy] = np.minimum(best[:-dy], row2[dy:] + d2)
    d = np.sqrt(best)
    return np.where(inside, np.maximum(d - 0.5, 0.01) , 0).astype(np.float32)

def fbm(shape, cell, octaves=4, seed=0, gain=0.5):
    cy, cx = cell if isinstance(cell, tuple) else (cell, cell)
    rng = np.random.default_rng(seed); h, w = shape; out = np.zeros(shape, np.float32); amp = 1; tot = 0
    for _ in range(octaves):
        gh, gw = max(2, int(h / cy) + 2), max(2, int(w / cx) + 2)
        g = Image.fromarray(rng.random((gh, gw)).astype(np.float32))
        g = np.asarray(g.resize((w, h), Image.BICUBIC)); out += g * amp; tot += amp; amp *= gain; cy, cx = max(1.5, cy / 2), max(1.5, cx / 2)
    return out / tot

def ramp(t, stops):
    """stops: [(pos, '#hex'), ...]"""
    t = np.clip(t, 0, 1); xs = [p for p, _ in stops]; cs = np.array([rgb(c) for _, c in stops])
    return np.stack([np.interp(t, xs, cs[:, i]) for i in range(3)], -1).astype(np.float32)

# ---- geometry helpers -------------------------------------------------------------------
def bez(p, n=40):
    p = [np.array(q, float) for q in p]; t = np.linspace(0, 1, n)[:, None]
    if len(p) == 3: return (1-t)**2*p[0] + 2*(1-t)*t*p[1] + t*t*p[2]
    return (1-t)**3*p[0] + 3*(1-t)**2*t*p[1] + 3*(1-t)*t*t*p[2] + t**3*p[3]
def chain(*curves):
    pts = [bez(c) for c in curves]; return np.vstack([pts[0]] + [p[1:] for p in pts[1:]])
def limb(spine, width):
    """Polygon along a spine; width(t) is the half width at t in 0..1."""
    s = np.asarray(spine, float); d = np.gradient(s, axis=0); d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9
    nrm = np.stack([-d[:, 1], d[:, 0]], 1); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(s, axis=0), axis=1))]; t = L / L[-1]
    w = np.array([width(x) for x in t])[:, None]
    return np.vstack([s + nrm * w, (s - nrm * w)[::-1]])
def poly(pts, **k):
    return '<path d="M' + ' L'.join(f'{x:.2f} {y:.2f}' for x, y in pts) + ' Z"/>'
def mirror(svg, w): return f'<g transform="translate({w} 0) scale(-1 1)">{svg}</g>'
def sym(svg, w): return svg + mirror(svg, w)
def swap(svg): return f'<g transform="matrix(0 1 1 0 0 0)">{svg}</g>'   # mirror over the diagonal
def both(svg): return svg + swap(svg)

class Piece:
    def __init__(s, w, h, pad=48, key=(-0.50, -0.72, 0.62), bounce='#ff7a30', seed=1):
        s.w, s.h, s.pad = w, h, pad; s.W, s.H = (w + 2*pad) * SS, (h + 2*pad) * SS
        s.rgb = np.zeros((s.H, s.W, 3), np.float32); s.a = np.zeros((s.H, s.W), np.float32)
        s.glow = np.zeros((s.H, s.W, 3), np.float32); s.seed = seed
        k = np.array(key, np.float32); s.key = k / np.linalg.norm(k); s.bounce = rgb(bounce)
        s.cool = (.86, .97, 1.0); s.win = None
    def mask(s, svg):
        doc = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{s.W}" height="{s.H}" '
               f'viewBox="{-s.pad} {-s.pad} {s.w+2*s.pad} {s.h+2*s.pad}"><g fill="#fff">{svg}</g></svg>')
        png = subprocess.run(['rsvg-convert'], input=doc.encode(), stdout=subprocess.PIPE, check=True).stdout
        return np.asarray(Image.open(io.BytesIO(png)).convert('RGBA'))[..., 3].astype(np.float32) / 255
    def grid(s):
        y, x = np.mgrid[0:s.H, 0:s.W].astype(np.float32); x, y = x / SS - s.pad, y / SS - s.pad
        return (x[s.win], y[s.win]) if s.win else (x, y)
    def box(s, m, grow):
        ys, xs = np.flatnonzero(m.max(1) > .003), np.flatnonzero(m.max(0) > .003); g = int(grow * SS) + 2
        if not len(ys): return None
        return slice(max(0, ys[0] - g), min(s.H, ys[-1] + g + 1)), slice(max(0, xs[0] - g), min(s.W, xs[-1] + g + 1))
    def over(s, col, al):
        al = np.clip(al, 0, 1); na = al + s.a * (1 - al)
        s.rgb = np.where(na[..., None] > 1e-5, (col * al[..., None] + s.rgb * (s.a * (1 - al))[..., None]) / np.maximum(na, 1e-5)[..., None], 0)
        s.a = na
    def shadow(s, m, dx=2.0, dy=3.5, soft=3.5, amt=0.75, outside=0.55):
        sh = np.roll(m, (int(dy*SS), int(dx*SS)), (0, 1)); sh = blur(sh, soft * SS * 0.6)
        contact = blur(m, 1.2 * SS)
        k = np.clip(np.maximum(sh * amt, contact * amt * 0.8), 0, 1) * (1 - m)
        s.rgb *= 1 - (k * (s.a > 0.02))[..., None] * np.array(s.cool, np.float32)   # shadows keep a little of the bounce hue
        s.over(np.zeros(3, np.float32), k * outside * (1 - s.a))
    def metal(s, svg, stops, bevel=6, depth=1.0, profile='round', grain=0.25, graincell=7, wear=0.5, grime=0.6,
              spec=0.6, gloss=26, speccol='#fff4d8', outline=1.3, shadow=True, tint=None, bounce=0.25, sh={}, mottle=0.13, micro=0.6, streak=None, clip=None):
        """Sculpt the shape and light it. bevel/outline in units."""
        full = svg if isinstance(svg, np.ndarray) else s.mask(svg); w = s.box(full, 16)
        if w is None: return full, full
        R, AA, G = s.rgb, s.a, s.glow; s.rgb, s.a, s.glow, s.win = R[w].copy(), AA[w].copy(), G[w].copy(), w
        d = s._metal(full[w], stops, bevel, depth, profile, grain, graincell, wear, grime, spec, gloss, speccol, outline, shadow, tint, bounce, sh, mottle, micro, streak, None if clip is None else clip[w])
        R[w], AA[w], G[w] = s.rgb, s.a, s.glow; s.rgb, s.a, s.glow, s.win = R, AA, G, None
        D = np.zeros_like(full); D[w] = d; return full, D
    def _metal(s, m, stops, bevel, depth, profile, grain, graincell, wear, grime, spec, gloss, speccol, outline, shadow, tint, bounce, sh, mottle, micro, streak, clip):
        if shadow: s.shadow(m, **sh)
        s.glow *= (1 - .9 * (m if clip is None else m * clip))[..., None]          # whatever lies under this piece is hidden, its light too
        b = bevel * SS; d = inner_distance(m, b + 2); t = np.clip(d / b, 0, 1)
        if profile == 'round': h = np.sqrt(np.maximum(0, 1 - (1 - t) ** 2))
        elif profile == 'ridge': h = t
        elif profile == 'cove': h = t ** 2
        elif profile == 'step': h = 0.55 * smooth(t / 0.35) + 0.45 * smooth((t - 0.6) / 0.35)
        else: h = smooth(t / 0.6)
        h = blur(h, 0.45 * SS) * b * depth * 0.55
        s.seed += 1
        n1 = fbm(m.shape, graincell * SS, 4, s.seed); n2 = fbm(m.shape, 2.2 * SS, 2, s.seed + 99)
        if streak:   # grain that runs along the piece: (length, width, height, tone[, 'x'|'y'|'xy'])
            ln, wd, ah, at = streak[:4]; ax = streak[4] if len(streak) > 4 else 'x'; gx_, gy_ = s.grid()
            sx = fbm(m.shape, (wd * SS, ln * SS), 4, s.seed + 7) if 'x' in ax else None; sy = fbm(m.shape, (ln * SS, wd * SS), 4, s.seed + 8) if 'y' in ax else None
            fib = sx if sy is None else (sy if sx is None else np.where(gx_ > gy_, sx, sy)); h = h + (fib - .5) * ah * SS
        h = h + (n1 - .5) * graincell * SS * grain + (n2 - .5) * SS * grain * micro
        gy, gx = np.gradient(h); nz = 1 / np.sqrt(gx*gx + gy*gy + 1); nx, ny = -gx * nz, -gy * nz
        diff = np.clip(nx*s.key[0] + ny*s.key[1] + nz*s.key[2], 0, 1)
        half = s.key + np.array([0, 0, 1], np.float32); half /= np.linalg.norm(half)
        sp = np.clip(nx*half[0] + ny*half[1] + nz*half[2], 0, 1) ** gloss
        back = np.clip(nx*0.55 + ny*0.75 + nz*0.05, 0, 1)
        curv = blur(h, 1.0*SS) - blur(h, 2.4*SS)              # + on ridges, - in creases
        curv = curv / (b * 0.12 + 1e-3)
        L = 0.10 + 0.82 * diff + np.clip(curv, 0, 1) * wear * 0.35 * (0.5 + n1) - np.clip(-curv, 0, 1) * grime * 0.45
        L += (n1 - .5) * mottle
        if streak: L += (fib - .5) * at
        col = ramp(L, stops)
        if tint is not None: col = tint(s, col, L, d / SS)
        col = col + back[..., None] * s.bounce * bounce
        col = col + (sp * spec * (0.55 + 0.9 * (n2 - .2)))[..., None] * rgb(speccol)
        edge = smooth(d / (outline * SS + 1e-3)) if outline else 1
        col = col * (0.22 + 0.78 * edge)[..., None] if outline else col
        s.over(np.clip(col, 0, 1.15), m if clip is None else m * clip); return d
    def recess(s, svg, amt=0.8, soft=2.5):
        """Darken inside a shape as if it were cut in (shadow falls from the top-left lip)."""
        m = s.mask(svg); inv = 1 - m
        sh = blur(np.roll(inv, (int(2.2*SS), int(1.4*SS)), (0, 1)), soft * SS * 0.6)
        s.rgb *= (1 - m * (0.25 + 0.75 * np.clip(sh, 0, 1)) * amt)[..., None]; return m
    def emit(s, m, col, strength=1.0, bloom=4, add=True):
        """Light source: paints itself and throws a bloom on everything around it."""
        c = col if isinstance(col, np.ndarray) and col.ndim == 3 else np.broadcast_to(rgb(col), m.shape + (3,))
        if add: s.over(c, np.clip(m, 0, 1) * np.clip(strength, 0, 1))
        w = s.box(m, bloom * 5)
        if w is None: return
        for r, k in ((bloom*0.5, .55), (bloom*1.4, .35), (bloom*3.2, .22)):
            s.glow[w] += np.stack([blur(c[w][..., i] * m[w], r * SS * 0.6) for i in range(3)], -1) * k * strength
    def gem(s, pts, stops, table=0.52, seed=3, glow=None, sub=1):
        """A cut stone: outer outline pts (units), sloped facets and a flat table."""
        P = np.array(pts, float); c = P.mean(0); n = len(P)
        if sub > 1:
            P = np.vstack([P[i] + (P[(i+1) % n] - P[i]) * k / sub for i in range(n) for k in range(sub)]); n = len(P)
        T = c + (P - c) * table; rng = np.random.default_rng(seed)
        big = 2; img = Image.new('L', (s.W, s.H), 0); dr = ImageDraw.Draw(img)
        px = lambda q: [((x + s.pad) * SS, (y + s.pad) * SS) for x, y in q]
        for i in range(n):
            j = (i+1) % n; mid = (P[i] + P[j]) / 2 - c; u = mid / (np.linalg.norm(mid) + 1e-9)
            l = 0.44 - 0.42 * (u[0]*0.45 + u[1]*0.8) + rng.uniform(-.07, .07)
            e = (P[i] + P[j]) / 2
            dr.polygon(px([P[i], e, T[i]]), fill=int(255*np.clip(l + .05, 0, 1)))
            dr.polygon(px([e, P[j], T[j]]), fill=int(255*np.clip(l - .05, 0, 1)))
            dr.polygon(px([T[i], e, T[j]]), fill=int(255*np.clip(l + .13, 0, 1)))
        dr.polygon(px(T), fill=118)
        L = np.asarray(img).astype(np.float32) / 255
        L = blur(L, 1) ; m = s.mask(poly(P)); tm = s.mask(poly(T)); X, Y = s.grid()
        r = np.abs(P - c).max(); gx, gy = (X - c[0]) / r, (Y - c[1]) / r
        L = L + tm * (0.28 * np.clip(gx*0.5 + gy*0.9 + .15, -1, 1))              # light leaving through the far side
        L = L + 0.10 * (1 - tm) * np.clip(gy, 0, 1)
        col = ramp(L, stops)
        edges = ''.join(f'<path d="M{P[i][0]} {P[i][1]}L{T[i][0]} {T[i][1]}" stroke="#fff" stroke-width=".7"/>' for i in range(n))
        edges += f'<path d="M' + 'L'.join(f'{x} {y}' for x, y in T) + 'Z" fill="none" stroke="#fff" stroke-width=".8"/>'
        em = s.mask(edges) * m; col = col + em[..., None] * 0.28
        d = inner_distance(m, 3*SS); col *= (0.35 + 0.65 * smooth(d / (1.6*SS)))[..., None]
        g = np.exp(-(((gx + .30) / .17)**2 + ((gy + .36) / .09)**2)); g2 = np.exp(-(((gx - .28)/.08)**2 + ((gy - .34)/.08)**2))
        col = col + (np.clip(g * .95 + g2 * .35, 0, 1) * m)[..., None]
        s.over(np.clip(col, 0, 1.2), m)
        if glow: s.emit(m, glow, 0.55, bloom=r*0.28, add=False)
    def finish(s, paint=2, glow=1.0, sat=1.08, crop=True):
        col = s.rgb;
        if paint: col = kuwahara(col * 1.0, paint)
        g = s.glow * glow
        lit = 1 - (1 - np.clip(col, 0, 1)) * np.exp(-g * 0.9)                     # screen-like light on the metal
        ga = np.clip(g.max(-1) * 0.62, 0, 0.85); gc = g / np.maximum(g.max(-1), 1e-4)[..., None]
        a = s.a + (1 - s.a) * ga
        out = np.where(a[..., None] > 1e-4, (lit * s.a[..., None] + gc * ((1 - s.a) * ga)[..., None]) / np.maximum(a, 1e-4)[..., None], 0)
        grey = out.mean(-1, keepdims=True); out = np.clip(grey + (out - grey) * sat, 0, 1)
        pm = np.dstack([out * a[..., None], a])
        im = Image.fromarray((np.clip(pm, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA')
        im = im.resize((s.W // SS, s.H // SS), Image.LANCZOS)
        arr = np.asarray(im).astype(np.float32) / 255; al = arr[..., 3:]
        arr = np.dstack([np.where(al > 1e-3, arr[..., :3] / np.maximum(al, 1e-3), 0).clip(0, 1), al])
        im = Image.fromarray((arr * 255 + .5).astype(np.uint8), 'RGBA')
        rgbp = im.convert('RGB').filter(ImageFilter.UnsharpMask(1.1, 70, 1)); rgbp.putalpha(im.getchannel('A'))
        return rgbp.crop((s.pad, s.pad, s.pad + s.w, s.pad + s.h)) if crop else rgbp

def kuwahara(c, r):
    """Edge-keeping smoothing that leaves flat dabs of color, like brushwork."""
    lum = c.mean(-1); n = r + 1
    def box(x):
        p = np.pad(x, [(r + 1, r)] * 2 + [(0, 0)] * (x.ndim - 2), mode='edge').astype(np.float64)
        q = p.cumsum(0).cumsum(1); return q
    H, W = lum.shape; Q = box(c); S = box(lum); S2 = box(lum**2); best = None
    iy = np.arange(H)[:, None] + r + 1; ix = np.arange(W)[None, :] + r + 1     # index of pixel in padded array
    def win(q, y0, y1, x0, x1):  # inclusive window
        y0, x0 = np.clip(y0 - 1, 0, None), np.clip(x0 - 1, 0, None); return q[y1, x1] - q[y0, x1] - q[y1, x0] + q[y0, x0]
    for sy in (-1, 1):
        for sx in (-1, 1):
            y0, y1 = (iy - r, iy) if sy < 0 else (iy, np.minimum(iy + r, H + 2*r)); x0, x1 = (ix - r, ix) if sx < 0 else (ix, np.minimum(ix + r, W + 2*r))
            area = (y1 - y0 + 1) * (x1 - x0 + 1); mu = win(S, y0, y1, x0, x1) / area; var = win(S2, y0, y1, x0, x1) / area - mu**2
            col = win(Q, y0, y1, x0, x1) / area[..., None]
            if best is None: best, out = var, col
            else: pick = var < best; out = np.where(pick[..., None], col, out); best = np.where(pick, var, best)
    return out.astype(np.float32)

def coil(x, y, ang, L, k0, k1, pw=2.0, n=70):
    """Spine that starts at (x, y) heading ang degrees (0 = right, -90 = up) and curls tighter toward its tip."""
    t = np.linspace(0, 1, n); k = k0 + (k1 - k0) * t ** pw; a = math.radians(ang) + np.r_[0, np.cumsum((k[1:] + k[:-1]) / 2 / (n - 1))]
    return np.stack([x + np.r_[0, np.cumsum(np.cos(a[:-1]))] * L / (n - 1), y + np.r_[0, np.cumsum(np.sin(a[:-1]))] * L / (n - 1)], 1)
def star(c, n, r0, r1, half, a0=0.0, alt=1.0):
    """n chisel-pointed rays from radius r0 to r1 (every other one alt times as long)."""
    out = ''
    for i in range(n):
        a = a0 + i * 2 * math.pi / n; R = r0 + (r1 - r0) * (alt if i % 2 else 1); q = lambda r, b: (c[0] + r * math.cos(b), c[1] + r * math.sin(b))
        out += poly([q(r0, a - half), q(R, a), q(r0, a + half)])
    return out
def circ(c, r): return f'<circle cx="{c[0]}" cy="{c[1]}" r="{r}"/>'
def ngon(c, r, n, a0=0.0): return [(c[0] + r * math.cos(a0 + i * 2 * math.pi / n), c[1] + r * math.sin(a0 + i * 2 * math.pi / n)) for i in range(n)]
def shard(p, x, y, ang, L, w, stops, seed=0, glow=None, skew=.25):
    """A prism of ice growing from (x, y) toward ang degrees: three long faces and a cut tip."""
    rng = np.random.default_rng(seed); a = math.radians(ang); ux, uy = math.cos(a), math.sin(a); vx, vy = -uy, ux
    P = lambda u, v: (x + ux * v * L + vx * u * w, y + uy * v * L + vy * u * w)
    sh = .70 + rng.uniform(-.06, .06); r1, r2 = -.30 + rng.uniform(-.1, .1), .42 + rng.uniform(-.1, .1); tip = P(skew * rng.choice([-1, 1]), 1)
    out = [P(-.72, -.05), P(-1, sh - .05), tip, P(1, sh + .04), P(.72, -.05)]; m = p.mask(poly(out)); p.shadow(m, dx=1.5, dy=2.5, soft=2.5, amt=.6); p.glow *= (1 - .6 * m)[..., None]
    img = Image.new('L', (p.W, p.H), 0); dr = ImageDraw.Draw(img); px = lambda q: [((i + p.pad) * SS, (j + p.pad) * SS) for i, j in q]
    def f(q, nu, base):  # face tone from which way it leans
        nx, ny = vx * nu, vy * nu; dr.polygon(px(q), fill=int(255 * np.clip(base - .34 * (nx * .5 + ny * .8) + rng.uniform(-.04, .04), 0, 1)))
    s1, s2 = P(r1, sh + .03), P(r2, sh - .02)
    f([P(-.72, -.05), P(-1, sh - .05), s1, P(r1, -.05)], -1, .46); f([P(r1, -.05), s1, s2, P(r2, -.05)], 0, .56); f([P(r2, -.05), s2, P(1, sh + .04), P(.72, -.05)], 1, .42)
    f([P(-1, sh - .05), tip, s1], -1, .64); f([s1, tip, s2], 0, .80); f([s2, tip, P(1, sh + .04)], 1, .54)
    X, Y = p.grid(); v = ((X - x) * ux + (Y - y) * uy) / L; u = ((X - x) * vx + (Y - y) * vy) / w
    rngs = fbm(m.shape, 9 * SS, 3, seed + 5); streak = np.clip(1 - np.abs(rngs - .5) / .012, 0, 1)
    T = blur(np.asarray(img).astype(np.float32) / 255, 1) + .26 * (np.clip(v, 0, 1) - .45) + (rngs - .5) * .16 + streak * .10
    col = ramp(T, stops); ln = lambda q, o: f'<path d="M{q[0][0]} {q[0][1]}L{q[1][0]} {q[1][1]}" stroke="#fff" stroke-opacity="{o}" stroke-width=".9"/>'
    e = p.mask(ln((P(r1, .05), s1), .7) + ln((P(r2, .05), s2), .45) + ln((s1, tip), .9) + ln((s2, tip), .7) + ln((s1, s2), .6) + ln((P(-1, sh-.05), s1), .6) + ln((s2, P(1, sh+.04)), .5)) * m
    col = col + e[..., None] * .5; d = inner_distance(m, 3 * SS); col *= (.35 + .65 * smooth(d / (1.3 * SS)))[..., None]
    p.over(np.clip(col, 0, 1.15), m * 1.0)
    if glow: p.emit(m * np.clip(v, 0, 1), glow, .22, bloom=5, add=False)
