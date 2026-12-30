"""Generates every ground / material texture used by the game (original work, no third-party assets).

Usage: python3 tools/textures/gen_textures.py assets/textures
All ground textures tile. Ground layers are packed into 2x6 atlases that Godot imports as texture arrays:
  ground_albedo.png  RGB = albedo (sRGB), A = height used for height-blending
  ground_normal.png  RG = normal (OpenGL), B = roughness, A = ambient occlusion
"""
import math, sys, os
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as ndi

N = 1024

def rng(s): return np.random.default_rng(s)

def fft_noise(seed, n=N, beta=1.8, lo=1.0, hi=1e9, aniso=(1.0, 1.0)):
    """Tileable 1/f^beta noise, normalised to 0..1."""
    r = rng(seed)
    fy = np.fft.fftfreq(n)[:, None] * n * aniso[1]
    fx = np.fft.fftfreq(n)[None, :] * n * aniso[0]
    f = np.sqrt(fx * fx + fy * fy)
    amp = np.where((f >= lo) & (f <= hi), 1.0 / np.maximum(f, 1e-6) ** beta, 0.0)
    x = np.fft.ifft2(np.fft.fft2(r.standard_normal((n, n))) * amp).real
    a, b = np.percentile(x, [0.5, 99.5])
    return np.clip((x - a) / (b - a), 0, 1)

def voronoi(seed, count, n=N, jitter=1.0):
    """Tileable worley: returns F1, F2, id."""
    from scipy.spatial import cKDTree
    r = rng(seed)
    g = int(np.sqrt(count))
    c = (np.stack(np.meshgrid(np.arange(g), np.arange(g)), -1).reshape(-1, 2) + 0.5 + (r.random((g * g, 2)) - 0.5) * jitter) / g * n
    t = cKDTree(np.mod(c, n), boxsize=n)
    yy, xx = np.mgrid[0:n, 0:n]
    d, i = t.query(np.stack([xx.ravel(), yy.ravel()], -1).astype(float), k=2, workers=1)
    return d[:, 0].reshape(n, n), d[:, 1].reshape(n, n), i[:, 0].reshape(n, n)

def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(dx * dx + dy * dy + 1)
    return np.stack([-dx / l * .5 + .5, dy / l * .5 + .5, 1 / l * .5 + .5], -1)

def ao_from_height(h, rad=12, k=2.2):
    b = ndi.gaussian_filter(h, rad, mode='wrap')
    return np.clip(1 - np.maximum(b - h, 0) * k, 0.25, 1)

def lerp(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 else t
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t

def ramp(x, stops):
    xs = [s[0] for s in stops]
    return np.stack([np.interp(x, xs, [s[1][c] for s in stops]) for c in range(3)], -1)

def rgb(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0

class Stamper:
    """Scatters small shapes with wrap-around and a z-test against the height map."""
    def __init__(self, alb, h): self.a, self.h, self.n = alb, h, h.shape[0]
    def put(self, cx, cy, ang, L, W, z, col, kind, vein=0.0, curve=0.0):
        R = int(max(L, W) * .5 + 2 + abs(curve) * L)
        yy, xx = np.mgrid[-R:R + 1, -R:R + 1].astype(np.float32)
        c, s = np.cos(ang), np.sin(ang)
        u = (xx * c + yy * s) / (L * .5); v = (-xx * s + yy * c)
        v = (v - curve * L * (u * u - .3)) / (W * .5)
        if kind == 'blade': w = np.clip((1 - u) * .5, 0, 1) ** .6; m = (np.abs(u) < 1) & (np.abs(v) < w); prof = 1 - np.abs(v) / np.maximum(w, .05) * .5
        elif kind == 'leaf': w = np.sqrt(np.clip(1 - u * u, 0, 1)) * (1 - .35 * u); m = (np.abs(u) < 1) & (np.abs(v) < w); prof = .65 + .35 * np.abs(v) / np.maximum(w, .05)
        elif kind == 'twig': m = (np.abs(u) < 1) & (np.abs(v) < 1); prof = np.sqrt(np.clip(1 - v * v, 0, 1))
        else: d = np.sqrt(u * u + v * v); m = d < 1; prof = np.sqrt(np.clip(1 - d * d, 0, 1))
        iy = (np.arange(-R, R + 1) + int(cy)) % self.n; ix = (np.arange(-R, R + 1) + int(cx)) % self.n
        I = np.ix_(iy, ix)
        hh = self.h[I]; nz = z + prof * .10
        m &= nz > hh
        shade = (.72 + .28 * prof)
        if vein: shade = shade * (1 - vein * (np.abs(v) < .10))
        A = self.a[I]; A[m] = (np.asarray(col)[None, :] * shade[m][:, None]); self.a[I] = A
        hh[m] = nz[m]; self.h[I] = hh

# ---- ground layers: each returns albedo(sRGB 0..1), height 0..1, roughness 0..1, normal strength ----
def grass():
    r = rng(1); n1, n2 = fft_noise(11, beta=1.6), fft_noise(12, beta=1.2, lo=3)
    a = lerp(rgb('2b2618'), rgb('3a3420'), n1); h = n1 * .25; st = Stamper(a, h)
    pal = [rgb(c) for c in ('4a5228', '5b6030', '6d6c3a', '3c4722', '7d7646', '525a2c')]
    for i in range(26000):
        x, y = r.random(2) * N; f = i / 26000
        c = pal[r.integers(6)] * (.62 + .5 * f) * (.85 + .3 * n2[int(y), int(x)])
        st.put(x, y, r.random() * 6.283, r.uniform(26, 58), r.uniform(3, 5.5), .18 + .55 * f * r.uniform(.6, 1), c, 'blade', curve=r.uniform(-.25, .25))
    return a, h, .88 + .08 * n2, 5

def forest():
    r = rng(2); n1 = fft_noise(21, beta=1.5)
    a = lerp(rgb('1d1610'), rgb('33271a'), n1); h = n1 * .3; st = Stamper(a, h)
    pal = [rgb(c) for c in ('4e3f2b', '5c4a30', '43382a', '695638', '372c20', '51472f', '5a4128')]
    for i in range(9000):  # needles
        x, y = r.random(2) * N
        st.put(x, y, r.random() * 6.283, r.uniform(22, 44), 2.2, .15 + .3 * r.random(), pal[r.integers(7)] * .8, 'twig')
    for i in range(3400):
        x, y = r.random(2) * N; f = i / 3400
        st.put(x, y, r.random() * 6.283, r.uniform(26, 54), r.uniform(14, 26), .2 + .5 * f, pal[r.integers(7)] * r.uniform(.6, 1.05), 'leaf', vein=.3, curve=r.uniform(-.1, .1))
    for i in range(130):
        x, y = r.random(2) * N
        st.put(x, y, r.random() * 6.283, r.uniform(70, 190), r.uniform(4, 9), r.uniform(.5, .72), rgb('3e3024') * r.uniform(.7, 1.1), 'twig', curve=r.uniform(-.1, .1))
    return a, h, .9 - .1 * n1, 6

def mud():
    n1, n2, n3 = fft_noise(31, beta=2.2), fft_noise(32, beta=1.3, lo=6), fft_noise(33, beta=1.0, lo=30)
    h = .55 * n1 + .32 * n2 + .13 * n3; r = rng(3)
    a = ramp(h, [(0, rgb('17130d')), (.4, rgb('2a2217')), (.7, rgb('3b3122')), (1, rgb('4a3f2d'))])
    st = Stamper(a, h)
    for i in range(1200):
        x, y = r.random(2) * N
        st.put(x, y, r.random() * 6.283, r.uniform(16, 50), r.uniform(2, 4), h[int(y), int(x)] + .02, rgb('41381f') * r.uniform(.6, 1.1), 'twig')
    wet = np.clip((.42 - h) / .18, 0, 1)
    return a * (1 - .3 * wet[..., None]), np.maximum(h, .3), .82 - .58 * wet, 7

def rock():
    n1, n2, n3 = fft_noise(41, beta=1.9), fft_noise(42, beta=1.1, lo=8), fft_noise(43, beta=1.6, aniso=(.35, 1.6), lo=2)
    f1, f2, idx = voronoi(44, 49); w = fft_noise(45, beta=1.5) * 46
    yy, xx = np.mgrid[0:N, 0:N]
    s = lambda q: q[(yy + w.astype(int)) % N, (xx + np.roll(w, 300, 0).astype(int)) % N]
    edge = np.clip((s(f2) - s(f1)) / 22, 0, 1); cell = rng(46).random(60)[s(idx) % 60]
    ridged = 1 - np.abs(2 * n3 - 1)
    h = np.clip(.32 * n1 + .22 * cell + .26 * ridged + .14 * n2, 0, 1) * (.55 + .45 * edge ** .5)
    a = ramp(np.clip(h * 1.1 + .15 * (n2 - .5), 0, 1), [(0, rgb('1f1e1d')), (.35, rgb('413f3b')), (.65, rgb('5e5b55')), (1, rgb('807b72'))])
    lich = np.clip((fft_noise(47, beta=1.7, lo=3) - .66) * 5, 0, 1) * np.clip(n2 * 1.6 - .3, 0, 1)
    return lerp(a, rgb('5c6046'), lich * .45), h, .82 + .1 * n2, 12

def snow():
    n1, n2, n3 = fft_noise(51, beta=2.3), fft_noise(52, beta=1.5, lo=6, aniso=(.85, 1.15)), fft_noise(53, beta=.6, lo=60)
    h = .55 * n1 + .33 * n2 + .12 * n3
    return ramp(h, [(0, rgb('9fa9b6')), (.5, rgb('c6ccd4')), (1, rgb('e2e5e8'))]), h, .62 + .25 * n3, 3.5

def sand():
    r = rng(6); n1, n2 = fft_noise(61, beta=2.0), fft_noise(62, beta=.4, lo=50)
    yy, xx = np.mgrid[0:N, 0:N] / N
    rip = .5 + .5 * np.sin(2 * np.pi * (14 * yy + 3 * xx + 1.5 * (n1 - .5) * 3))
    h = .5 * n1 + .17 * rip * (.3 + .7 * n1) + .1 * n2
    a = ramp(h + .3 * (n2 - .5), [(0, rgb('5a4d3a')), (.5, rgb('83735a')), (1, rgb('a3927a'))])
    st = Stamper(a, h)
    for i in range(420):
        x, y = r.random(2) * N; s = r.uniform(5, 18)
        st.put(x, y, r.random() * 6.283, s, s * r.uniform(.6, 1), h[int(y), int(x)] + .01, rgb(('6b655c', '7d7364', '948873', '4b4741')[r.integers(4)]), 'peb')
    return a, h, .9 - .1 * n1, 4

def cracked():
    n1, n2 = fft_noise(71, beta=1.8), fft_noise(72, beta=.9, lo=15); w = fft_noise(75, beta=1.6) * 40
    yy, xx = np.mgrid[0:N, 0:N]
    f1, f2, idx = voronoi(73, 100); g = lambda q: q[(yy + w.astype(int)) % N, (xx + np.roll(w, 200, 1).astype(int)) % N]
    e = np.clip((g(f2) - g(f1)) / 11, 0, 1); cell = rng(74).random(101)[g(idx) % 101]
    h = (.45 + .25 * cell + .2 * n1 + .1 * n2) * (.25 + .75 * e ** .6)
    a = ramp(np.clip(h + .2 * (n2 - .5), 0, 1), [(0, rgb('1e1712')), (.3, rgb('46382b')), (.6, rgb('6a5743')), (1, rgb('8a7459'))])
    r = rng(7); st = Stamper(a, h)
    for i in range(900):
        x, y = r.random(2) * N; s = r.uniform(5, 30) * r.random() + 5
        st.put(x, y, r.random() * 6.283, s, s * r.uniform(.6, 1), h[int(y), int(x)], rgb(('5d5146', '75675a', '8c7c6a', '453b33')[r.integers(4)]), 'peb')
    return a, h, .9 + .06 * n2, 8

def moss():
    r = rng(8); n1, n2, n3 = fft_noise(81, beta=2.0), fft_noise(82, beta=1.2, lo=12), fft_noise(83, beta=.5, lo=50)
    h = .5 * n1 + .32 * n2 + .18 * n3
    a = ramp(np.clip(h + .3 * (n3 - .5), 0, 1), [(0, rgb('14160c')), (.4, rgb('28301a')), (.7, rgb('3c4724')), (1, rgb('56612f'))])
    st = Stamper(a, h)
    for i in range(700):
        x, y = r.random(2) * N
        st.put(x, y, r.random() * 6.283, r.uniform(20, 42), r.uniform(10, 20), h[int(y), int(x)] + .02, rgb(('4d3921', '37291a', '5e4a2b')[r.integers(3)]) * r.uniform(.6, 1), 'leaf', vein=.3)
    return a, h, .93 - .05 * n1, 7

def gravel():
    r = rng(9); n1, n2 = fft_noise(91, beta=1.9), fft_noise(92, beta=.8, lo=30)
    a = lerp(rgb('2b2722'), rgb('4a443b'), n2); h = .12 * n1 + .05 * n2; st = Stamper(a, h)
    pal = [rgb(c) for c in ('5f5b54', '75706a', '4c4843', '867d70', '6a6156', '3f3d3b')]
    for i in range(9000):
        x, y = r.random(2) * N; f = i / 9000; s = (r.uniform(9, 20) if r.random() < .8 else r.uniform(22, 62)) * (.7 + .5 * n1[int(y), int(x)])
        st.put(x, y, r.random() * 6.283, s, s * r.uniform(.55, .95), .1 + .55 * f * r.uniform(.5, 1), pal[r.integers(6)] * r.uniform(.65, 1.1), 'peb')
    return a, h, .86 - .1 * n2, 8

def heath():
    r = rng(10); n1, n2 = fft_noise(94, beta=1.6), fft_noise(95, beta=1.2, lo=3)
    a = lerp(rgb('2a2115'), rgb('41351f'), n1); h = n1 * .25; st = Stamper(a, h)
    pal = [rgb(c) for c in ('8a7746', '9a8650', '75643a', '6b6236', 'a08f5e', '5e522f')]
    for i in range(24000):
        x, y = r.random(2) * N; f = i / 24000
        st.put(x, y, r.random() * 6.283, r.uniform(30, 66), r.uniform(2.6, 5), .18 + .55 * f * r.uniform(.6, 1), pal[r.integers(6)] * (.55 + .5 * f) * (.85 + .3 * n2[int(y), int(x)]), 'blade', curve=r.uniform(-.3, .3))
    for i in range(1500):
        x, y = r.random(2) * N
        if n2[int(y), int(x)] > .55: st.put(x, y, r.random() * 6.283, 11, 7, .75, rgb(('6d4a63', '7d5a70', '574a3a')[r.integers(3)]), 'leaf')
    return a, h, .9 + .06 * n2, 5

def rootfloor():
    a, h, ro, s = forest(); r = rng(11); m1, m2 = fft_noise(96, beta=1.8), fft_noise(97, beta=.7, lo=40)
    k = np.clip((m1 - .42) * 5, 0, 1); a = lerp(a * .85, ramp(m2, [(0, rgb('1b2110')), (.6, rgb('343e20')), (1, rgb('4d5a2d'))]), k * .85); h = h * (1 - .3 * k) + .35 * k * (.6 + .4 * m2)
    st = Stamper(a, h)
    for i in range(46):  # exposed roots
        x, y = r.random(2) * N
        st.put(x, y, r.uniform(-.7, .7) + (1.57 if r.random() < .4 else 0), r.uniform(200, 420), r.uniform(12, 30), r.uniform(.55, .8), rgb('46382a') * r.uniform(.7, 1.1), 'twig', curve=r.uniform(-.16, .16))
    for i in range(500):
        x, y = r.random(2) * N; st.put(x, y, r.random() * 6.283, r.uniform(24, 46), r.uniform(12, 22), .9, rgb(('5a4527', '6b4e28', '40331f')[r.integers(3)]) * r.uniform(.6, 1), 'leaf', vein=.3)
    return a, h, .92 - .06 * m2, 7

def strata():
    """Layered cliff rock: x runs along the cliff, y up the wall."""
    n1, n2, n3 = fft_noise(98, beta=1.7), fft_noise(99, beta=1.0, lo=12), fft_noise(90, beta=1.7, aniso=(.22, 1.0), lo=2); r = rng(12)
    yy, xx = np.mgrid[0:N, 0:N]; w = (fft_noise(89, beta=2.1, aniso=(.6, 1)) - .5) * 150
    cuts = np.sort(np.concatenate([[0], np.cumsum(r.uniform(30, 120, 40))])); cuts = cuts[cuts < N - 25]; y2 = (yy + w) % N; b = np.searchsorted(cuts, y2, side='right') - 1
    lo = cuts[b]; hi = np.append(cuts, N)[b + 1]; t = (y2 - lo) / (hi - lo); tone = r.random(60)[b]; out = r.random(60)[b]
    e = np.clip(np.minimum(y2 - lo, hi - y2) / 6, 0, 1)
    vert = np.clip(np.abs(((xx + 90 * n3 + 211 * b) % (120 + 60 * (b % 3))) - 4) / 5, 0, 1) ** .7     # upright joints
    h = np.clip((.30 + .42 * out + .20 * n3 + .12 * n2 - .12 * t) * (.35 + .65 * e ** .6) * (.6 + .4 * vert), 0, 1)
    a = ramp(np.clip(h * .8 + .35 * (tone - .5) + .2 * n2, 0, 1), [(0, rgb('1f1d1b')), (.3, rgb('45403a')), (.6, rgb('66605a')), (1, rgb('8d857a'))])
    lich = np.clip((n1 - .62) * 4, 0, 1) * np.clip(n2 * 1.6 - .4, 0, 1)
    return lerp(a, rgb('545a40'), lich * .5), h, .84 + .1 * n2, 13

GROUND = [grass, forest, mud, rock, snow, sand, cracked, moss, gravel, heath, rootfloor, strata]

def ground_layer(i):
    a, h, ro, s = GROUND[i]()
    h = (h - h.min()) / (np.ptp(h) + 1e-6)
    nm = normal_from_height(ndi.gaussian_filter(h, .7, mode='wrap'), s)
    ao = ao_from_height(h)
    # Remove low-frequency brightness so tiling is not obvious from a distance.
    lum = a.mean(-1); a = a * (lum.mean() / (ndi.gaussian_filter(lum, 90, mode='wrap') + 1e-4))[..., None] ** .8
    to8 = lambda x: (np.clip(x, 0, 1) * 255 + .5).astype(np.uint8)
    return to8(np.dstack([a, h])), to8(np.dstack([nm[..., 0], nm[..., 1], np.broadcast_to(ro, h.shape), ao]))

# ---- object materials ----
def bark(seed, dark, light, plate):
    n = 512; n1 = fft_noise(seed, n, 1.4, aniso=(.16, 1.0), lo=1.2); n2 = fft_noise(seed + 1, n, 1.0, lo=8)
    ridged = 1 - np.abs(2 * n1 - 1); h = np.clip(ridged ** plate * .8 + .2 * n2, 0, 1)
    moss_m = np.clip((fft_noise(seed + 2, n, 1.8) - .62) * 4, 0, 1)
    return lerp(lerp(rgb(dark), rgb(light), h), rgb('39421f'), moss_m * .55), h, 7
def birch_bark():
    n = 512; g, f = fft_noise(261, n, 1.5), fft_noise(262, n, 1.2, aniso=(.25, 2.2), lo=4); lines = np.clip((f - .68) * 9, 0, 1); k = np.clip((fft_noise(263, n, 1.8, aniso=(1, .8)) - .7) * 6, 0, 1)
    a = lerp(rgb('8f897c'), rgb('c9c4b6'), g); a = lerp(a, rgb('2a2622'), np.clip(lines + k, 0, 1) * .9); return a, .6 * g - .5 * lines - .4 * k + .5, 4
def moss_bark():
    a, h, s = bark(95, '1f1c17', '5d5547', .8); m, f = fft_noise(265, 512, 1.6), fft_noise(266, 512, .8, lo=20); k = np.clip((m - .35) * 4, 0, 1)
    return lerp(a, lerp(rgb('232c14'), rgb('56662c'), f), k * .9), h * (1 - .4 * k) + .4 * k * f, 7
def planks():
    n = 512; g = fft_noise(101, n, 1.3, aniso=(.06, 1), lo=2); yy, xx = np.mgrid[0:n, 0:n]
    b = xx // 64; e = np.minimum(xx % 64, 63 - xx % 64); v = rng(5).random(8)[b]
    h = (.55 + .35 * g + .1 * v) * np.clip(e / 3, .15, 1)
    return lerp(rgb('2a2019'), rgb('6b5742'), np.clip(g * .75 + v * .3, 0, 1)) * np.clip(e / 3, .3, 1)[..., None], h, 6
def plaster():
    n = 512; g, f = fft_noise(111, n, 1.7), fft_noise(112, n, .9, lo=10)
    h = .6 * g + .4 * f
    return lerp(rgb('5f5442'), rgb('9c8f78'), np.clip(g * .8 + f * .3, 0, 1)), h, 4
def masonry():
    n = 512; h = np.zeros((n, n)); a = np.zeros((n, n, 3)); r = rng(121); g, f = fft_noise(122, n, 1.6), fft_noise(123, n, 1.0, lo=8)
    yy, xx = np.mgrid[0:n, 0:n]; warp = ((fft_noise(124, n, 1.6) - .5) * 14)
    y2 = (yy + warp) % n; row = (y2 // 64).astype(int); off = np.array([0, 40, 14, 70, 25, 55, 5, 62])[row]
    x2 = (xx + np.roll(warp, 100, 0) + off) % n; wd = 512 / 5; col = (x2 // wd).astype(int)
    e = np.minimum(np.minimum(y2 % 64, 64 - y2 % 64), np.minimum(x2 % wd, wd - x2 % wd))
    tone = r.random((8, 6))[row, col]; m = np.clip((e - 2) / 7, 0, 1)
    h = m ** .6 * (.6 + .2 * tone + .2 * f); base = lerp(rgb('46433e'), rgb('77726a'), np.clip(tone * .6 + f * .5, 0, 1))
    a = lerp(rgb('25221d'), base, m); ms = np.clip((g - .58) * 4, 0, 1)
    return lerp(a, rgb('3b4325'), ms * .55), h, 9
def shingle():
    n = 512; g, f = fft_noise(131, n, 1.3, aniso=(.1, 1), lo=2), fft_noise(132, n, 1.7); yy, xx = np.mgrid[0:n, 0:n]
    row = yy // 64; r = rng(133); x2 = (xx + row * 27) % n; col = x2 // 32; t = r.random((8, 16))[row, col]
    ey = (yy % 64) / 64; ex = np.minimum(x2 % 32, 31 - x2 % 32)
    h = (.25 + .6 * ey + .15 * t) * np.clip(ex / 2, .3, 1)
    a = lerp(rgb('231c17'), rgb('54483b'), np.clip(g * .6 + t * .5, 0, 1)) * (.55 + .45 * np.clip(ey * 6, 0, 1))[..., None] * np.clip(ex / 2, .4, 1)[..., None]
    return lerp(a, rgb('3a4123'), np.clip((f - .6) * 4, 0, 1) * .6), h, 7
def cloth():
    n = 512; yy, xx = np.mgrid[0:n, 0:n]; w = .5 + .25 * np.sin(xx * np.pi / 2) + .25 * np.sin(yy * np.pi / 2); g = fft_noise(141, n, 1.7)
    return lerp(rgb('8a8a8a'), rgb('d0d0d0'), np.clip(.5 * w + .6 * g, 0, 1)), .5 * w + .5 * g, 2.5
def leather():
    n = 512; f1, f2, i = voronoi(151, 1600, n); g = fft_noise(152, n, 1.6); e = np.clip((f2 - f1) / 4, 0, 1)
    return lerp(rgb('241811'), rgb('5b4330'), np.clip(.4 * e + .6 * g, 0, 1)), .7 * e + .3 * g, 3

def thatch():
    n = 512; g, f = fft_noise(161, n, 1.0, aniso=(1.0, .05), lo=6), fft_noise(162, n, 1.7); yy, xx = np.mgrid[0:n, 0:n]; r = rng(163)
    ey = ((yy + 10 * np.sin(xx / 512 * 25.13) + 14 * (fft_noise(164, n, 1.2, aniso=(1, .3)) - .5)) % 128) / 128
    h = .55 * g + .35 * ey + .1 * f
    a = lerp(rgb('3a2f1c'), rgb('90794c'), np.clip(g * .8 + f * .25, 0, 1)) * (.5 + .5 * np.clip(ey * 4, 0, 1))[..., None]
    return lerp(a, rgb('4a4a26'), np.clip((f - .6) * 3, 0, 1) * .6), h, 7
def slate():
    n = 512; g, f = fft_noise(171, n, 1.4), fft_noise(172, n, 1.8); yy, xx = np.mgrid[0:n, 0:n]
    row = yy // 64; r = rng(173); x2 = (xx + row * 32 + (row % 3) * 11) % n; col = x2 // 64; t = r.random((8, 8))[row, col]
    ey = (yy % 64) / 64; ex = np.minimum(x2 % 64, 63 - x2 % 64); h = (.3 + .5 * ey + .2 * t + .1 * g) * np.clip(ex / 2, .3, 1)
    a = lerp(rgb('23262a'), rgb('565b60'), np.clip(g * .5 + t * .6, 0, 1)) * (.5 + .5 * np.clip(ey * 7, 0, 1))[..., None] * np.clip(ex / 2, .45, 1)[..., None]
    return lerp(a, rgb('45492c'), np.clip((f - .62) * 4, 0, 1) * .55), h, 6
def logs():
    n = 512; g, k = fft_noise(181, n, 1.3, aniso=(.05, 1), lo=2), fft_noise(182, n, 1.6); yy, xx = np.mgrid[0:n, 0:n]; r = rng(183)
    b = yy // 128; u = (yy % 128) / 64 - 1; rd = np.sqrt(np.clip(1 - (u * .98) ** 2, 0, 1)); t = r.random(4)[b]
    a = lerp(rgb('2c231b'), rgb('75624d'), np.clip(g * .7 + t * .25 + k * .15, 0, 1)) * (.25 + .75 * rd)[..., None]
    return a, .75 * rd + .25 * g, 8
def cobble():
    n = 512; f1, f2, i = voronoi(191, 64, n, .75); g, f = fft_noise(192, n, 1.6), fft_noise(193, n, 1.0, lo=8); e = np.clip((f2 - f1 - 3) / 16, 0, 1); t = rng(194).random(65)[i % 65]
    h = e ** .5 * (.65 + .2 * t + .15 * f); a = lerp(rgb('241f19'), lerp(rgb('48443e'), rgb('7a746a'), np.clip(t * .7 + f * .4, 0, 1)), np.clip(e * 2.2, 0, 1))
    return lerp(a, rgb('3d4526'), np.clip((g - .6) * 4, 0, 1) * .4), h, 8
def limewash():
    n = 512; g, f, k = fft_noise(201, n, 1.8), fft_noise(202, n, .9, lo=10), fft_noise(203, n, 1.4)
    crack = np.clip(1 - np.abs(2 * k - 1) * 28, 0, 1) * (g > .5); h = .5 * g + .4 * f - .5 * crack
    a = lerp(rgb('94866c'), rgb('c4b99f'), np.clip(g * .7 + f * .35, 0, 1)); st = np.clip((fft_noise(204, n, 2.0, aniso=(1, .4)) - .62) * 3, 0, 1)
    return lerp(lerp(a, rgb('6b5a42'), st * .5), rgb('4d4233'), crack * .6), h, 4
def ancientstone():
    n = 512; g, f, k = fft_noise(211, n, 1.7), fft_noise(212, n, 1.0, lo=8), fft_noise(213, n, 1.6); yy, xx = np.mgrid[0:n, 0:n]; w = (fft_noise(214, n, 1.7) - .5) * 5
    y2 = (yy + w) % n; row = (y2 // 128).astype(int); x2 = (xx + w + np.array([0, 128, 60, 190])[row]) % n; col = (x2 // 256).astype(int); t = rng(215).random((4, 2))[row, col]
    e = np.minimum(np.minimum(y2 % 128, 127 - y2 % 128), np.minimum(x2 % 256, 255 - x2 % 256)); m = np.clip(e / 5, 0, 1); chip = np.clip((k - .7) * 6, 0, 1)
    h = (m ** .5 * (.7 + .1 * t + .2 * f)) * (1 - .35 * chip); a = lerp(rgb('25241f'), lerp(rgb('5b5a50'), rgb('8b887a'), np.clip(t * .5 + g * .4 + f * .2, 0, 1)), m)
    return lerp(a * (1 - .2 * chip[..., None]), rgb('46502c'), np.clip((g - .55) * 4, 0, 1) * .6), h, 7
def bone():
    n = 512; g, f = fft_noise(221, n, 1.5, aniso=(.2, 1), lo=2), fft_noise(222, n, 1.8); k = np.clip((f - .5) * 2.4, 0, 1)
    return lerp(lerp(rgb('8d8068'), rgb('cdc3a9'), g), rgb('5a4c36'), k * .6), g, 5
def rust():
    n = 512; g, f = fft_noise(231, n, 1.5), fft_noise(232, n, 1.0, lo=10); k = np.clip((g - .45) * 4, 0, 1)
    return lerp(lerp(rgb('34343a'), rgb('55555a'), f), lerp(rgb('4a2614'), rgb('7d4a26'), f), k), .5 * g + .5 * f, 4
def fur():
    n = 512; g, f = fft_noise(241, n, .9, aniso=(1, .1), lo=6), fft_noise(242, n, 1.7)
    return lerp(rgb('2b2018'), rgb('76604a'), np.clip(g * .75 + f * .35, 0, 1)), g, 7
def rug():
    n = 512; yy, xx = np.mgrid[0:n, 0:n]; w = .5 + .25 * np.sin(xx * np.pi / 2) + .25 * np.sin(yy * np.pi / 2); f = fft_noise(251, n, 1.7); u, v = np.abs(xx / n - .5) * 2, np.abs(yy / n - .5) * 2; m = np.maximum(u, v)
    dia = (np.abs(((u * 4) % 1) - .5) + np.abs(((v * 4) % 1) - .5)); a = np.where((dia < .32)[..., None], rgb('8a6b3a'), rgb('5a1f1a')); a = np.where((m > .80)[..., None], rgb('2a2530'), a); a = np.where(((m > .84) & (m < .90))[..., None], rgb('8f7748'), a)
    return a * (.55 + .5 * f)[..., None] * (.8 + .3 * w)[..., None], w, 2.5

OBJ = dict(thatch=thatch, slate=slate, logs=logs, cobble=cobble, limewash=limewash, ancientstone=ancientstone, bone=bone, rust=rust, fur=fur, rug=rug, bark_birch=lambda: birch_bark(), bark_moss=lambda: moss_bark(), bark_pine=lambda: bark(91, '241c17', '6a5848', 1.4), bark_oak=lambda: bark(95, '1f1c17', '5d5547', .8), bark_dead=lambda: bark(98, '2c2a28', '7c776f', 1.0),
           planks=planks, plaster=plaster, masonry=masonry, shingle=shingle, cloth=cloth, leather=leather)

def obj_tex(args):
    k, out = args; a, h, s = OBJ[k]()
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f'{out}/{k}_albedo.png')
    Image.fromarray((normal_from_height(h, s) * 255).astype(np.uint8)).save(f'{out}/{k}_normal.png')

# ---- alpha cards (drawn at 2x, downsampled, colour bled into transparent areas to avoid halos) ----
def finish(im, path, size):
    im = im.resize(size, Image.LANCZOS); a = np.asarray(im).astype(float); al = a[..., 3:] / 255
    w = ndi.gaussian_filter(al[..., 0], 14) + 1e-4
    bl = np.stack([ndi.gaussian_filter(a[..., c] * al[..., 0], 14) / w for c in range(3)], -1)
    a[..., :3] = a[..., :3] * al + bl * (1 - al)
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA').save(path)
def shade(c, k): return tuple(int(np.clip(v * 255 * k, 0, 255)) for v in c) + (255,)

def leafpoly(d, x, y, ang, L, W, c, r, lum=1.0):
    u = np.linspace(0, 1, 9); w = np.sin(u * np.pi) ** .8 * (1 - .3 * u) * W / 2; ca, sa = np.cos(ang), np.sin(ang)
    P = [(x + ca * L * t - sa * q, y + sa * L * t + ca * q) for t, q in zip(u, w)]; Q = [(x + ca * L * t + sa * q, y + sa * L * t - ca * q) for t, q in zip(u, w)]
    k = r.uniform(.68, 1.12) * lum; M = [(x + ca * L * t, y + sa * L * t) for t in u]
    d.polygon(P + M[::-1], fill=shade(c, k)); d.polygon(Q + M[::-1], fill=shade(c, k * .8)); d.line(M, fill=shade(c, k * .6), width=2)

def branch_card(kind, out):
    S = 1024; im = Image.new('RGBA', (S, S)); d = ImageDraw.Draw(im); r = rng({'needle': 201, 'broad': 202, 'dead': 203, 'broad_dark': 204, 'birch': 215, 'snowneedle': 206, 'rust': 207, 'thorn': 208, 'scrub': 209}[kind])
    base = {'needle': ['2e3a22', '3a472a', '263019', '46502f'], 'broad': ['4c5426', '5d6230', '3d4720', '6f6a35'], 'broad_dark': ['2f3a20', '3b4427', '28321c', '47482a'], 'dead': ['3a332c'], 'birch': ['6f7434', '848341', '5a6530', '9a8a45'], 'snowneedle': ['2b362a', '354234'], 'rust': ['6e4a24', '7d5a2a', '5c3c20', '84692f'], 'thorn': ['3b3a2c', '2c2d24', '4a3f33'], 'scrub': ['6a6a48', '7b7550', '565a3c']}[kind]
    base = [rgb(c) for c in base]; bk = rgb('3a2d22')
    def twig(x, y, ang, L, w, depth):
        px, py = x, y; steps = max(3, int(L / 22))
        for i in range(steps):
            ang += r.uniform(-.13, .13); qx, qy = px + np.cos(ang) * L / steps, py + np.sin(ang) * L / steps
            d.line([(px, py), (qx, qy)], fill=shade(bk, r.uniform(.7, 1.2)), width=max(5 if kind == 'dead' else 2, int(w * (1 - .7 * i / steps))))
            if kind in ('needle', 'snowneedle') and (depth > 0 or i > 1):
                for _ in range(16):
                    t = r.random(); s = r.choice([-1, 1]); an = ang + s * r.uniform(.5, 1.15); l = r.uniform(26, 46)
                    x0, y0 = px + (qx - px) * t, py + (qy - py) * t
                    d.line([(x0, y0), (x0 + np.cos(an) * l, y0 + np.sin(an) * l)], fill=shade(base[r.integers(len(base))], r.uniform(.6, 1.2)), width=3)
            if kind == 'snowneedle' and (depth > 0 or i > 1):
                for _ in range(3):
                    x0, y0 = px + (qx - px) * r.random() + r.uniform(-14, 14), py + (qy - py) * r.random() + r.uniform(-14, 14); q = r.uniform(12, 30); d.ellipse([x0 - q, y0 - q * .7, x0 + q, y0 + q * .7], fill=shade(rgb('d5dce4'), r.uniform(.8, 1.05)))
            big = {'broad': (40, 72, 21, 34, 2), 'broad_dark': (42, 76, 22, 35, 2), 'rust': (40, 74, 22, 35, 2), 'birch': (30, 50, 21, 31, 2), 'thorn': (24, 46, 10, 18, 2), 'scrub': (30, 60, 8, 14, 5)}.get(kind)
            if big and depth > 0:
                for _ in range(big[4]):
                    s = r.choice([-1, 1]); leafpoly(d, qx, qy, ang + s * r.uniform(.3, 1.4), r.uniform(big[0], big[1]), r.uniform(big[2], big[3]), base[r.integers(len(base))], r, .52 + .62 * min(1, math.hypot(qx - S / 2, (qy - S * .72) * .8) / (S * .46)))
            if depth < (2 if 'needle' not in kind else 1) and i > 0:
                for s in (-1, 1):
                    if r.random() < {'needle': .95, 'snowneedle': .95, 'dead': .34, 'thorn': .6, 'scrub': .7}.get(kind, .22 if depth else .26): twig(qx, qy, ang + s * r.uniform(.55, .95), L * (r.uniform(.32, .52) if kind in ('needle', 'snowneedle', 'dead', 'thorn', 'scrub') else r.uniform(.42, .62)) * (1.25 - i / steps), w * .55, depth + 1)
            px, py = qx, qy
    twig(S / 2, S - 6, -np.pi / 2, S * .82, 15, 0)
    finish(im, f'{out}/card_{kind}.png', (512, 512))

def plant_card(kind, out):
    S = 1024; im = Image.new('RGBA', (S, S)); d = ImageDraw.Draw(im); r = rng({'grass': 301, 'fern': 302, 'reed': 303, 'flower': 304, 'drygrass': 305}.get(kind, sum(map(ord, kind))))
    def blade(x, L, w, lean, c):
        t = np.linspace(0, 1, 12); X = x + lean * L * t ** 2; Y = S - L * t * (1 - .12 * abs(lean) * t); W = w * (1 - t) ** .7
        d.polygon([(a - b, y) for a, b, y in zip(X, W, Y)] + [(a + b, y) for a, b, y in zip(X[::-1], W[::-1], Y[::-1])], fill=c); return X[-1], Y[-1]
    P = {'grass': ['4c5428', '5e6231', '3f4a22', '757041'], 'drygrass': ['7d6c45', '8f7c52', '66583a', '6d6a3f'], 'reed': ['565a30', '6b673a', '474c29'], 'flower': ['465026', '3c4722'], 'fern': ['35431f', '435127', '2b381b'], 'willow': ['5b6636', '6d7440', '4a5630'], 'tallgrass': ['857a4c', '6f6d3c', '9a8a58', '5f6335'], 'wheat': ['a08a4c', 'b39a58', '8c783f'], 'heather': ['3f4427', '4c4a2c'], 'daisy': ['4a5429', '3c4722'], 'foxglove': ['3f4c26', '4d5a2e'], 'poppy': ['4a5429', '56602f'], 'bramble': ['3a4524', '4b5229', '2e381d'], 'vine': ['33401f', '435026', '28331a'], 'toxic': ['3c4a2e', '4a3a48', '2f3d28'], 'cabbage': ['5d7040', '6f8150', '4c5e36'], 'lily': ['3e5230', '4d6238'], 'cobweb': ['a8a8a4'], 'herbs': ['5a6038', '6b6a44', '4b4f30']}[kind]
    P = [rgb(c) for c in P]
    if kind in ('grass', 'drygrass', 'flower'):
        for i in range(62 if kind != 'flower' else 40):
            x = np.clip(r.normal(.5, .13), .15, .85); q = 1 - 1.5 * abs(x - .5)
            blade(S * x, S * r.uniform(.25, .95) * q, r.uniform(4.5, 9), (x - .5) * 1.5 + r.uniform(-.3, .3), shade(P[r.integers(len(P))], r.uniform(.75, 1.3)))
        if kind == 'flower':
            for i in range(16):
                x, y = blade(S * r.uniform(.25, .75), S * r.uniform(.5, .92), 5, r.uniform(-.3, .3), shade(P[0], .9))
                c = rgb(('8d86a8', 'b0a894', '7a5560')[r.integers(3)])
                for k in range(6): leafpoly(d, x, y, k * 1.047 + r.random(), 32, 18, c, r)
    if kind == 'reed':
        for i in range(46):
            c = P[r.integers(3)]; x, y = blade(S * r.uniform(.2, .8), S * r.uniform(.5, .97), r.uniform(5, 10), r.uniform(-.2, .2), shade(c, r.uniform(.6, 1.15)))
            if i % 4 == 0: d.rounded_rectangle([x - 10, y - 10, x + 10, y + 100], 10, fill=shade(rgb('3f2a1a'), r.uniform(.8, 1.2)))
    if kind == 'willow':  # a curtain of hanging strands; the card is attached at the bottom edge
        for i in range(34):
            x = S * r.uniform(.12, .88); y = S - r.uniform(0, 60); an = -np.pi / 2 + (x / S - .5) * .5; L = S * r.uniform(.5, .95); m = int(L / 24); w = r.uniform(-.02, .02)
            for j in range(m):
                q = (x + np.cos(an) * 24, y + np.sin(an) * 24); an += w; d.line([(x, y), q], fill=shade(rgb('4a4028'), 1), width=3); x, y = q
                for s2 in (-1, 1): leafpoly(d, x, y, an + s2 * r.uniform(.25, .7), r.uniform(38, 62), r.uniform(9, 14), P[r.integers(3)], r)
    if kind in ('tallgrass', 'wheat'):
        for i in range(48 if kind == 'tallgrass' else 40):
            x = np.clip(r.normal(.5, .17), .1, .9); x, y = blade(S * x, S * r.uniform(.45, .97), r.uniform(3.5, 7), (x - .5) * .9 + r.uniform(-.16, .16), shade(P[r.integers(len(P))], r.uniform(.7, 1.2)))
            if i % (3 if kind == 'tallgrass' else 1) == 0:
                for k in range(10 if kind == 'tallgrass' else 9): s2 = -1 if k % 2 else 1; leafpoly(d, x, y + k * 11, -np.pi / 2 + s2 * .5, 34, 13, P[-1] * 1.05, r)
    if kind in ('daisy', 'poppy', 'foxglove', 'heather'):
        for i in range(34): x = np.clip(r.normal(.5, .15), .15, .85); blade(S * x, S * r.uniform(.2, .55), r.uniform(5, 10), (x - .5) * 1.6 + r.uniform(-.3, .3), shade(P[r.integers(len(P))], r.uniform(.75, 1.2)))
        for i in range({'daisy': 13, 'poppy': 9, 'foxglove': 6, 'heather': 26}[kind]):
            x, y = blade(S * r.uniform(.25, .75), S * r.uniform(.45, .93), 5, r.uniform(-.3, .3), shade(P[0], .9))
            if kind == 'daisy':
                for k in range(9): leafpoly(d, x, y, k * .698, 34, 15, rgb('c4c0ae'), r)
                d.ellipse([x - 9, y - 9, x + 9, y + 9], fill=shade(rgb('a5853a'), 1))
            if kind == 'poppy':
                for k in range(5): leafpoly(d, x, y, k * 1.257 + .3, 46, 44, rgb('7a221a'), r)
                d.ellipse([x - 9, y - 9, x + 9, y + 9], fill=shade(rgb('1d1614'), 1))
            if kind == 'foxglove':
                for k in range(15): s2 = -1 if k % 2 else 1; q = 1 - k / 18; leafpoly(d, x + s2 * 4, y + (15 - k) * 22, np.pi / 2 - s2 * 1.0, 56 * (1.2 - q * .6), 26 * (1.2 - q * .6), rgb(('6d4a78', '7f5a86', '5b3c68')[k % 3]), r)
            if kind == 'heather':
                for k in range(16): s2 = -1 if k % 2 else 1; leafpoly(d, x, y + k * 11, -np.pi / 2 + s2 * .8, 24, 15, rgb(('6f4a68', '835b78', '5d4058')[k % 3]), r)
    if kind in ('bramble', 'vine', 'herbs'):
        for i in range({'bramble': 13, 'vine': 11, 'herbs': 16}[kind]):
            x, y, an = S * r.uniform(.4, .6), S - 5, -np.pi / 2 + r.uniform(-1.0, 1.0) * (.35 if kind != 'bramble' else 1); m = int(r.uniform(18, 36)); w = r.uniform(-.07, .07)
            for j in range(m):
                q = (x + np.cos(an) * 26, y + np.sin(an) * 26); an += w + r.uniform(-.08, .08); d.line([(x, y), q], fill=shade(rgb('4a3428'), 1), width=5); x, y = q
                if j > 2:
                    for s2 in (-1, 1): leafpoly(d, x, y, an + s2 * r.uniform(.6, 1.3), r.uniform(34, 64), r.uniform(24, 40), P[r.integers(3)], r)
                if kind == 'bramble' and r.random() < .16: q2 = 11; d.ellipse([x - q2, y - q2 + 14, x + q2, y + q2 + 14], fill=shade(rgb(('3a1526', '5c1a22')[r.integers(2)]), 1.1))
    if kind in ('toxic', 'cabbage'):
        for i in range(9 if kind == 'toxic' else 13):
            an = -np.pi / 2 + (i / (8 if kind == 'toxic' else 12) - .5) * 2.4; leafpoly(d, S / 2, S - 8, an, S * r.uniform(.5, .85), S * (.17 if kind == 'toxic' else .28), P[i % len(P)], r)
        if kind == 'toxic':
            for i in range(5): x, y = blade(S * r.uniform(.4, .6), S * r.uniform(.6, .9), 7, r.uniform(-.4, .4), shade(rgb('4a3a48'), 1)); d.ellipse([x - 26, y - 34, x + 26, y + 26], fill=shade(rgb('7b3a5e'), r.uniform(.8, 1.2))); d.ellipse([x - 12, y - 24, x + 6, y - 4], fill=shade(rgb('a86a8a'), 1))
    if kind == 'lily':
        for i in range(15):
            x, y, q = S * r.uniform(.14, .86), S * r.uniform(.14, .86), S * r.uniform(.05, .12); a0 = r.uniform(0, 360); d.pieslice([x - q, y - q, x + q, y + q], a0, a0 + 325, fill=shade(P[i % 2], r.uniform(.75, 1.15)))
            for k in range(8): d.line([(x, y), (x + np.cos(k * .785) * q * .85, y + np.sin(k * .785) * q * .85)], fill=shade(P[i % 2], .65), width=2)
            if i % 5 == 0:
                for k in range(10): leafpoly(d, x, y, k * .628, q * .7, q * .3, rgb('c2b8bd'), r)
    if kind == 'cobweb':
        for k in range(9):
            an = -k * np.pi / 16; d.line([(0, S), (np.cos(an) * S * 1.3, S + np.sin(an) * S * 1.3)], fill=(180, 180, 175, 190), width=3)
        for j in range(3, 26): d.arc([-j * 38, S - j * 38, j * 38, S + j * 38], 270, 360, fill=(180, 180, 175, 150), width=2)
    if kind == 'fern':  # one frond pointing up
        x, y, an = S / 2, S - 4, -np.pi / 2
        for i in range(44):
            t = i / 44; q = (x + np.cos(an) * 21, y + np.sin(an) * 21); d.line([(x, y), q], fill=shade(rgb('3a3018'), 1), width=int(9 * (1 - t) + 2)); x, y = q
            L = 330 * np.sin(np.clip(t * 1.05 + .1, 0, 1) * np.pi) ** .8 * (1 - .25 * t) + 14
            for s in (-1, 1):
                a2 = an + s * (1.25 - .35 * t); m = max(4, int(L / 20))
                for j in range(m):
                    u = j / m; px, py = x + np.cos(a2) * L * u, y + np.sin(a2) * L * u; l = 34 * (1 - u) + 10
                    for s2 in (-1, 1): leafpoly(d, px, py, a2 + s2 * 1.0, l, 13, P[r.integers(3)], r)
    finish(im, f'{out}/card_{kind}.png', (512, 512))

def tracks_card(kind, out):
    """Foot prints pressed into the ground, 4 m long and 1 m wide: dark hollows with a lit rim. kind: paw, hoof or claw."""
    W, H = 512, 2048; h = np.zeros((H, W)); r = rng(sum(map(ord, kind))); yy, xx = np.mgrid[0:H, 0:W]
    def dent(x, y, a, b, ang=0., k=1.):
        ca, sa = np.cos(ang), np.sin(ang); u, v = (xx - x) * ca + (yy - y) * sa, -(xx - x) * sa + (yy - y) * ca; q = (u / a) ** 2 + (v / b) ** 2; np.maximum(h, np.clip(1.25 - q, 0, 1) * k, out=h)
    for i in range(8 if kind != 'claw' else 4):
        s = 1 if i % 2 else -1; x = W / 2 + s * (52 if kind != 'claw' else 120) + r.uniform(-14, 14); y = H * (i + .5) / (8 if kind != 'claw' else 4) + r.uniform(-16, 16); t = r.uniform(-.12, .12)
        if kind == 'paw': dent(x, y + 14, 30, 24, t); [dent(x + dx, y + dy, 11, 15, t) for dx, dy in ((-30, -16), (-11, -34), (11, -34), (30, -16))]
        elif kind == 'hoof': [dent(x + q * 13, y, 11, 27, q * .12) for q in (-1, 1)]
        else: dent(x, y + 40, 62, 74, t); [dent(x + dx, y + dy, 17, 52, dx * .007) for dx, dy in ((-62, -40), (0, -70), (62, -40))]; [dent(x + dx * 1.18, y + dy - 58, 7, 24, dx * .007) for dx, dy in ((-62, -40), (0, -70), (62, -40))]
    h = ndi.gaussian_filter(h, 2.5); fade = np.clip(np.minimum(yy, H - yy) / 260, 0, 1); edge = np.clip(ndi.gaussian_filter(h, 9) - h, 0, 1); a = np.clip(h * .62 + edge * .5, 0, 1) * fade
    c = np.zeros((H, W, 4)); c[..., :3] = np.array([26, 20, 15]) * h[..., None] + np.array([150, 138, 118]) * np.clip(edge * 2, 0, 1)[..., None]; c[..., 3] = a * 255
    Image.fromarray(np.clip(c, 0, 255).astype(np.uint8), 'RGBA').resize((256, 1024), Image.LANCZOS).save(f'{out}/card_{kind}.png')
TRACKS = ('paw', 'hoof', 'claw')

def pack_ground(L, out):
    for j, name in enumerate(('ground_albedo', 'ground_normal')):
        im = np.concatenate([np.concatenate([L[r * 2][j], L[r * 2 + 1][j]], 1) for r in range(len(L) // 2)], 0)
        Image.fromarray(im, 'RGBA').save(f'{out}/{name}.png')

BRANCH = ('needle', 'broad', 'broad_dark', 'dead', 'birch', 'snowneedle', 'rust', 'thorn', 'scrub')
PLANT = ('grass', 'drygrass', 'fern', 'reed', 'flower', 'willow', 'tallgrass', 'wheat', 'heather', 'daisy', 'foxglove', 'poppy', 'bramble', 'vine', 'toxic', 'cabbage', 'lily', 'cobweb', 'herbs')

def main():
    """python3 gen_textures.py <folder> [names]   Without names everything is rebuilt; "ground" stands for the ground arrays."""
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); only = sys.argv[2:]
    if only:
        with Pool(4) as p:
            j = [p.apply_async(obj_tex, ((k, out),)) for k in OBJ if k in only] + [p.apply_async(branch_card, (k, out)) for k in BRANCH if k in only] + [p.apply_async(plant_card, (k, out)) for k in PLANT if k in only]
            j += [p.apply_async(tracks_card, (k, out)) for k in TRACKS if k in only]
            if 'ground' in only: pack_ground(p.map(ground_layer, range(len(GROUND)), chunksize=1), out)
            [x.get() for x in j]
        return
    with Pool(4) as p:
        o = p.map_async(obj_tex, [(k, out) for k in OBJ])
        b = p.starmap_async(branch_card, [(k, out) for k in BRANCH])
        c = p.starmap_async(plant_card, [(k, out) for k in PLANT]); t = p.starmap_async(tracks_card, [(k, out) for k in TRACKS])
        L = p.map(ground_layer, range(len(GROUND)), chunksize=1); o.get(); b.get(); c.get(); t.get()
    pack_ground(L, out)
    n = [fft_noise(400 + i, 256, 1.6, lo=2) for i in range(2)]
    Image.fromarray((normal_from_height(n[0], 9) * 255).astype(np.uint8)).save(f'{out}/water_normal.png')
    Image.fromarray((np.dstack([fft_noise(410 + i, 256, 1.5 - .2 * i) for i in range(3)]) * 255).astype(np.uint8)).save(f'{out}/noise_rgb.png')

if __name__ == '__main__': main()
