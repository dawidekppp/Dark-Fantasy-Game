"""Fins and other thin swept surfaces, shared by sea_beings.py and sea_floor.py."""
from organic import *
A = np.array

def fin(h, rows, thick, w, paint, mirror=True, nc=7, ns=9, ragged=0., seed=0):
    """Thin swept surface. rows: (leading edge, trailing edge) from root to tip. w(k) -> weights at span k. ragged tears the trailing edge."""
    L = A([r[0] for r in rows], float); T = A([r[1] for r in rows], float); x = np.linspace(0, len(rows) - 1, ns); I = np.arange(len(rows)); cr = lambda M: np.stack([np.interp(x, I, M[:, i]) for i in range(3)], 1); L, T = cr(L), cr(T); r = np.random.default_rng(seed)
    if ragged: T = T + (L - T) * (ragged * r.random(ns) * np.linspace(.2, 1, ns))[:, None]
    c = np.linspace(0, 1, nc); P = L[:, None] * (1 - c)[None, :, None] + T[:, None] * c[None, :, None]
    N = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    pr = (np.sqrt(np.clip(c, 0, 1)) * (1 - c) * 2.6)[None, :] * np.linspace(1, .22, ns)[:, None] * thick
    v = np.concatenate([(P + N * pr[..., None]).reshape(-1, 3), (P - N * pr[..., None]).reshape(-1, 3)]); n = np.concatenate([N.reshape(-1, 3), -N.reshape(-1, 3)]); m = ns * nc; f = []
    for j in range(ns - 1):
        for i in range(nc - 1): a = j * nc + i; f += [(a, a + nc, a + nc + 1, a + 1), (m + a, m + a + 1, m + a + nc + 1, m + a + nc)]
    for i in range(nc - 1): a = (ns - 1) * nc + i; f.append((a, m + a, m + a + 1, a + 1)[::-1])
    W = [w(j / (ns - 1)) for j in range(ns) for _ in range(nc)] * 2; f = [q for q in f]
    # Faces have to agree with the normals.
    q = f[0]; g = np.cross(v[q[1]] - v[q[0]], v[q[2]] - v[q[0]]); f = f if g @ n[q[0]] > 0 else [t[::-1] for t in f]
    for mi in ((0, 1) if mirror else (0,)):
        vv, nn, ff, ww = v, n, f, W
        if mi: vv = v * (-1, 1, 1); nn = n * (-1, 1, 1); ff = [t[::-1] for t in f]; ww = [{mir(k): z for k, z in q.items()} for q in W]
        h.p.add(vv, nn, ff, paint(vv, nn, None), list(ww))
