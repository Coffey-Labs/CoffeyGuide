# Shared frame pieces: seamless rails, and a composer that dresses a window for previews.
import sys, numpy as np
from concurrent.futures import ProcessPoolExecutor
from relief import *
A, B = 74, 102     # the rail's outer and inner line
TILE = 512
def rect(x0, y0, x1, y1): return f'<rect x="{x0}" y="{y0}" width="{x1-x0}" height="{y1-y0}"/>'
def edge_piece(rails, vertical, **kw):
    """One seamless stretch of rail: rendered long, then the ends cross-faded into each other."""
    o = 64; p = Piece(128 if vertical else TILE + o, TILE + o if vertical else 128, **kw)
    rails(p, -60, TILE + o + 60, vertical=vertical)
    a = np.asarray(p.finish()).astype(np.float32)
    if vertical: a = a.transpose(1, 0, 2)
    k = np.linspace(0, 1, o)[None, :, None]; out = a[:, :TILE].copy(); out[:, :o] = a[:, :o] * k + a[:, TILE:TILE+o] * (1 - k)
    if vertical: out = out.transpose(1, 0, 2)
    return Image.fromarray((out + .5).clip(0, 255).astype(np.uint8), 'RGBA')
def lips(p, f, x0, x1, stops, w=7.5, spec=.4, **k):
    for y0, y1 in ((A - 2, A - 2 + w), (B + 2 - w, B + 2)):
        p.metal(f(rect(x0, y0, x1, y1)), stops, bevel=w/2, **{**dict(grain=.08, wear=.8, gloss=40, spec=spec, sh=dict(amt=.6, soft=2, dx=1, dy=1.6)), **k})
def seam(p, x0, vertical, corner, seed, stops, strength=.9, wander=18, w0=.9, w1=2.4, bloom=4):
    X, Y = p.grid(); n = fbm(X.shape, 19*SS, 4, seed); n2 = fbm(X.shape, 7*SS, 3, seed + 1); M = (A + B) / 2
    def one(U, V):
        pin = np.clip(np.abs(U - 256) / 26, 0, 1) if corner else np.clip(np.minimum(np.abs(U), np.abs(U - TILE)) / 26, 0, 1)
        return np.clip(1.25 - np.abs(V - M - (n - .5) * wander * pin) / (w0 + w1 * np.clip(n2 * 1.9 - .6, 0, 1) * pin), 0, 1) * np.clip((U - x0) * 2, 0, 1)
    m = np.maximum(one(X, Y), one(Y, X)) if corner else (one(Y, X) if vertical else one(X, Y))
    p.emit(m * p.a, ramp(m * .7 + n2 * .35, stops), strength, bloom=bloom)
def job(a): mod, fn = a; m = __import__(mod); return fn, getattr(m, fn)()
def build(mod, only=None):
    names = only or ['corner', 'top', 'bottom', 'edge_h', 'edge_v']
    with ProcessPoolExecutor(5) as ex: out = dict(ex.map(job, [(mod, n) for n in names]))
    for k, v in out.items(): v.save(f'{mod}_{k}.png')
    return out
def load(mod): return {k: Image.open(f'{mod}_{k}.png') for k in ('corner', 'top', 'bottom', 'edge_h', 'edge_v')}
def dress(canvas, box, P, u, crest=1.0, bottom=True):
    """Frame box (x0,y0,x1,y1) on canvas; u = pixels per unit. The rail's outer line sits on the box."""
    x0, y0, x1, y1 = box; rs = lambda im, w, h: im.resize((max(1, round(w)), max(1, round(h))), Image.LANCZOS)
    c = rs(P['corner'], 256*u, 256*u); cw = c.width; off = round(A * u); W, H = x1 - x0, y1 - y0
    def put(im, x, y): canvas.alpha_composite(im, (round(x), round(y)))
    ex0, ex1 = x0 - off + cw, x1 + off - cw; ey0, ey1 = y0 - off + cw, y1 + off - cw
    n = max(1, round((ex1 - ex0) / (TILE * u))); tw = (ex1 - ex0) / n; eh = rs(P['edge_h'], 10, 10)
    strip = Image.new('RGBA', (ex1 - ex0, round(128*u)))
    for i in range(n):
        a, b = round(i*tw), round((i+1)*tw); strip.paste(rs(P['edge_h'], b - a, 128*u), (a, 0))
    put(strip, ex0, y0 - off); put(strip.transpose(Image.FLIP_TOP_BOTTOM), ex0, y1 + off - strip.height)
    n = max(1, round((ey1 - ey0) / (TILE * u))); th = (ey1 - ey0) / n; strip = Image.new('RGBA', (round(128*u), ey1 - ey0))
    for i in range(n):
        a, b = round(i*th), round((i+1)*th); strip.paste(rs(P['edge_v'], 128*u, b - a), (0, a))
    put(strip, x0 - off, ey0); put(strip.transpose(Image.FLIP_LEFT_RIGHT), x1 + off - strip.width, ey0)
    fx, fy = Image.FLIP_LEFT_RIGHT, Image.FLIP_TOP_BOTTOM
    put(c, x0 - off, y0 - off); put(c.transpose(fx), x1 + off - cw, y0 - off)
    put(c.transpose(fy), x0 - off, y1 + off - cw); put(c.transpose(fx).transpose(fy), x1 + off - cw, y1 + off - cw)
    t = rs(P['top'], P['top'].width*u*crest, P['top'].height*u*crest); put(t, (x0 + x1 - t.width)/2, y0 + (A+B)/2*u - off - t.height*P.get('topy', .62))
    if bottom:
        b = rs(P['bottom'], P['bottom'].width*u*crest, P['bottom'].height*u*crest); put(b, (x0 + x1 - b.width)/2, y1 - 16*u - b.height*P.get('boty', .42))
