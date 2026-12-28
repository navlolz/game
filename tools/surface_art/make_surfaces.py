"""Makes the seamless surface textures in assets/surf: what paint, plastic and metal look like up close.
_c = shade (multiplied over the colour), _n = bumps, _r = roughness. Run: python3 tools/surface_art/make_surfaces.py"""
import numpy as np, os
from PIL import Image
N = 512; rng = np.random.default_rng(5); OUT = os.path.join(os.path.dirname(__file__), '../../assets/surf'); os.makedirs(OUT, exist_ok=True)
fx = np.fft.fftfreq(N)[None, :] * N; fy = np.fft.fftfreq(N)[:, None] * N
def field(lo, hi, sx=1.0, sy=1.0):      # seamless noise between two scales (waves per tile)
    f = np.hypot(fx * sx, fy * sy); g = np.exp(-(f / hi) ** 2) * (1 - np.exp(-(f / lo) ** 2))
    q = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * g).real; return q / q.std()
def blur(a, s): return np.fft.ifft2(np.fft.fft2(a) * np.exp(-(np.hypot(fx, fy) * s / N * 2.2) ** 2)).real
def scratches(n, long, wid, spread=np.pi, base=0.0):
    a = np.zeros((N, N))
    for _ in range(n):
        x, y = rng.random(2) * N; t = base + (rng.random() - .5) * spread; L = long * (.3 + rng.random()); c = (rng.random() - .5) * .006; s = rng.random() * .8 + .2
        for k in np.arange(0, L, .5):
            a[int(y) % N, int(x) % N] = max(a[int(y) % N, int(x) % N], s * np.sin(np.pi * k / L)); x += np.cos(t) * .5; y += np.sin(t) * .5; t += c * .5
    return blur(a, wid)
def normal(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    z = 1 / np.sqrt(dx * dx + dy * dy + 1); return np.stack([-dx * z, dy * z, z], -1) * .5 + .5
def out(name, c, h, k, r):
    s = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    s(np.repeat(np.clip(c, 0, 1)[..., None], 3, axis=-1)).save(f'{OUT}/{name}_c.webp', quality=88)
    s(normal(h, k)).save(f'{OUT}/{name}_n.webp', quality=92)
    s(r).convert('L').save(f'{OUT}/{name}_r.webp', quality=85)
sm = lambda a, lo, hi: np.clip((a - lo) / (hi - lo), 0, 1) ** 2 * (3 - 2 * np.clip((a - lo) / (hi - lo), 0, 1))
# painted board and moulded plastic: orange peel, hand marks, scuffs
peel = field(80, 190); smudge = sm(field(1.5, 5), .4, 2.2); scuff = scratches(70, 60, .8); nick = sm(field(30, 90), 3.0, 3.6)
out('paint', .955 + .012 * field(2, 7) - .06 * smudge - .16 * scuff / max(scuff.max(), 1e-6) + .05 * nick, peel * .3 - 1.4 * nick - 1.2 * scuff / scuff.max(), .32, .80 + .10 * field(2, 8) * .5 + .05 * smudge - .1 * nick)
# metal: brushed lines, long scratches, dull patches
lines = field(3, 200, .02, 1.0); scr = scratches(160, 120, .7); dull = sm(field(1.5, 6), .1, 1.9)
out('metal', .93 + .035 * lines * .5 - .045 * dull + .09 * scr / scr.max(), lines * .22 - 1.3 * scr / scr.max(), .30, .74 + .05 * lines * .5 + .12 * dull)
