"""Detail textures for people and creatures. Usage: python3 tools/textures/gen_beings.py assets/textures
being_detail.png packs four tiling height maps: R fur, G scaly hide, B woven cloth, A skin and leather grain.
being_card.png holds four fur tufts side by side with alpha."""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt
OUT = sys.argv[1]; N = 512; R = np.random.default_rng(11)
nz = lambda s, sy=None: (lambda x: (x - x.min()) / (x.max() - x.min()))(gaussian_filter(R.standard_normal((N, N)), (sy or s, s), mode='wrap'))
def eq(x): r = np.argsort(np.argsort(x.ravel())); return (r / r.max()).reshape(x.shape)
yy, xx = np.mgrid[0:N, 0:N]
def warp(x, a, s): dx, dy = (nz(s) - .5) * a, (nz(s) - .5) * a; return x[(yy + dy).astype(int) % N, (xx + dx).astype(int) % N]
fur = eq(warp(eq(nz(1.1, 13)) * .6 + eq(nz(2.6, 26)) * .5, 60, 34)) * .8 + .2 * nz(9)
def cells(n, seed):
    r = np.random.default_rng(seed); p = r.random((n, 2)) * N; d1 = np.full((N, N), 1e9); d2 = d1.copy()
    for a, b in p:
        d = np.hypot((yy - a + N / 2) % N - N / 2, ((xx - b + N / 2) % N - N / 2)); m = d < d1; d2 = np.where(m, d1, np.minimum(d2, d)); d1 = np.where(m, d, d1)
    return np.clip((d2 - d1) / 9, 0, 1)
hide = warp(cells(260, 1) ** .6 * .75 + cells(900, 2) ** .7 * .25, 14, 9)
weave = (np.abs(np.sin(xx * np.pi / 4)) * ((yy // 4 + xx // 4) % 2) + np.abs(np.sin(yy * np.pi / 4)) * ((yy // 4 + xx // 4 + 1) % 2)) * .6 + .4 * nz(1.4)
grain = eq(nz(1.6)) * .4 + .6 * warp(cells(1500, 5), 10, 6)
Image.fromarray((np.dstack([fur, hide, weave, grain]).clip(0, 1) * 255).astype(np.uint8), 'RGBA').save(OUT + '/being_detail.png')
W, H = 1024, 256; a = np.zeros((H, W)); g = np.zeros((H, W)); gy, gx = np.mgrid[0:H, 0:W]
for c in range(4):
    for i in range(95):
        x0 = c * 256 + 128 + R.normal(0, 34); L = R.uniform(.35, 1.0) ** .8 * (1 - .45 * abs(x0 - c * 256 - 128) / 110); bend = R.normal(0, 26) + (x0 - c * 256 - 128) * .25; w0 = R.uniform(2.6, 5.2); sh = R.uniform(.45, 1)
        t = np.arange(0, 1, .004); X = x0 + bend * t ** 1.8; Y = H - 1 - t * L * (H - 4); w = w0 * (1 - t) ** .75 + .5
        for x, y, r in zip(X, Y, w):
            x0i, x1i, yi = int(x - r), int(x + r) + 1, int(y)
            if x0i > c * 256 + 2 and x1i < c * 256 + 253: a[yi, x0i:x1i] = 1; g[yi, x0i:x1i] = sh * (.75 + .25 * (1 - abs(np.arange(x0i, x1i) - x) / (r + 1)))
a = gaussian_filter(a, .5); idx = distance_transform_edt(a < .5, return_indices=True)[1]; g = g[idx[0], idx[1]]
Image.fromarray((np.dstack([g, g, g, a]) * 255).clip(0, 255).astype(np.uint8), 'RGBA').save(OUT + '/being_card.png')
