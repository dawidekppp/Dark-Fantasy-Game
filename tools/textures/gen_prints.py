"""Footprints of giants, burned rings and craters, as colour with alpha plus a normal map.
Usage: python3 tools/textures/gen_prints.py assets/textures"""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
OUT = sys.argv[1]; N = 256; R = np.random.default_rng(5)
y, x = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1; y = -y          # forward (toes) is up in the picture, which is -Z of a decal
def nz(s): v = gaussian_filter(R.standard_normal((N, N)), s, mode='wrap'); return v / np.abs(v).max()
wx, wy = x + nz(9) * .05, y + nz(9) * .05
def ell(cx, cy, a, b, rot=0.):
    c, s = np.cos(rot), np.sin(rot); u, v = (wx - cx) * c + (wy - cy) * s, -(wx - cx) * s + (wy - cy) * c
    return np.clip((1 - np.sqrt((u / a) ** 2 + (v / b) ** 2)) * 5, 0, 1)
def claw(cx, cy, l, w, rot): return ell(cx, cy, w, l, rot)
m = np.maximum.reduce
def hoof(): return m([ell(-.27, .02, .23, .66, -.06), ell(.27, .02, .23, .66, .06), ell(-.24, -.72, .1, .12), ell(.24, -.72, .1, .12)])
def claw3(): return m([ell(0, -.25, .3, .3)] + [claw(np.sin(a) * .5, -.2 + np.cos(a) * .52, .42, .13, a * -1) for a in (-.75, 0, .75)] + [claw(0, -.68, .22, .1, 0)])
def roundp(): return m([ell(0, -.08, .68, .66)] + [ell(np.sin(a) * .74, -.05 + np.cos(a) * .72, .15, .2, -a) for a in (-.75, -.26, .26, .75)])
def paw(): return m([ell(0, -.3, .46, .34), ell(-.2, -.48, .22, .2), ell(.2, -.48, .22, .2)] + [ell(px, py, .17, .24, -px * .5) for px, py in ((-.56, .16), (-.21, .46), (.21, .46), (.56, .16))] + [ell(px, py, .04, .12, -px * .5) for px, py in ((-.62, .47), (-.23, .8), (.23, .8), (.62, .47))])
def longp(): return m([ell(0, -.45, .2, .36), ell(0, .05, .24, .5)] + [ell(px, py, .08, .3, -px * .6) for px, py in ((-.24, .5), (-.08, .62), (.08, .62), (.24, .5))])
rad = np.hypot(wx, wy); ang = np.arctan2(wy, wx)
def save(name, depth, dark, alpha, rough=.25, tint=(.16, .125, .095)):
    depth = gaussian_filter(depth, 2.); rim = np.clip(gaussian_filter(depth, 9) - depth, 0, 1) * 1.6
    h = -depth * 1.0 + rim * .55 + nz(2.2) * .05 * alpha + nz(5) * rough * .3 * alpha
    gx, gy = np.gradient(h, axis=1) * N * .055, np.gradient(h, axis=0) * N * .055
    n = np.dstack([-gx, gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    a = np.clip(alpha, 0, 1) * np.clip((1 - np.maximum(abs(x), abs(y))) * 14, 0, 1)
    c = np.array(tint)[None, None] * (1 + nz(3)[..., None] * .35) * (1.25 - .75 * dark[..., None])
    Image.fromarray((np.dstack([c.clip(0, 1), a]) * 255).astype(np.uint8), 'RGBA').save(f'{OUT}/print_{name}.png')
    Image.fromarray(np.dstack([(n * .5 + .5) * 255, a * 255]).astype(np.uint8), 'RGBA').save(f'{OUT}/print_{name}_n.png')
for name, f in (('hoof', hoof), ('claw', claw3), ('round', roundp), ('paw', paw), ('long', longp)):
    d = f(); halo = np.clip(gaussian_filter(d, 10) * 1.6, 0, 1); save(name, d, d, np.clip(d * .82 + halo * .3, 0, .86))
crack = np.clip(1 - abs(np.sin(ang * 5.5 + nz(20) * 1.3)) * 7 * (.25 + rad), 0, 1) * np.clip((.95 - rad) * 4, 0, 1)
bowl = np.clip((.62 - rad) * 2.6, 0, 1); save('crater', np.maximum(bowl * .9, crack * .7), np.maximum(bowl * .7, crack), np.clip(np.maximum(bowl * .7, crack * .85) + np.clip((.85 - rad) * 1.5, 0, .3), 0, .85), .9)
hole = np.clip((.36 - rad) * 6, 0, 1); ring = np.exp(-((rad - .56) / .16) ** 2)
save('ring', np.clip(hole + crack * .5 - ring * .5, -.6, 1), np.clip(hole + .75 * np.clip((.8 - rad) * 3, 0, 1), 0, 1), np.clip(np.clip((.92 - rad) * 2.6, 0, 1) * (.75 + nz(6) * .3) + crack * .4, 0, .95), 1., (.085, .07, .062))
