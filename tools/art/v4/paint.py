"""Overchurch v4 painter: draw characters as materials + tones, then light them like a pixel artist would.

Every primitive writes (material, tone, depth) into a buffer instead of a final colour. finish() then
  * lights forms from the upper left (lit top/left edges, darker far side),
  * drops a 1 px cast shadow under anything that sits in front (chin, belt, arm over the coat),
  * separates overlapping parts with a dark internal line on their shadow side,
  * adds a coloured outline (sel-out: each edge takes the darkest shade of the material it wraps),
  * tints the back edge with a faint warm candle rim.
Ramps are 5-step and hue-shifted (shadows go cool/violet, lights go warm), so nothing looks like flat fills.
"""
import colorsys
import numpy as np
from PIL import Image, ImageDraw


def hx(s, a=255):
    s = s.lstrip('#')
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def ramp(base, n=5, spread=0.16, hue_shift=0.035, sat=1.0):
    """Hue-shifted ramp around a mid colour. index 0 = deepest shadow, n-1 = brightest light."""
    if isinstance(base, str): base = hx(base)
    r, g, b = (c / 255 for c in base[:3])
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    mid = (n - 1) / 2
    out = []

    def toward(h0, h1, f):                        # circular hue interpolation
        d = ((h1 - h0 + 0.5) % 1.0) - 0.5
        return (h0 + d * f) % 1.0
    for i in range(n):
        k = (i - mid) / mid                       # -1 .. 1
        # shadows drift toward blue-violet, lights toward warm yellow
        hh = toward(h, 0.70, 0.22 * -k) if k < 0 else toward(h, 0.12, 0.14 * k)
        ll = min(0.96, max(0.03, l + spread * k * (1.15 if k > 0 else 1.0)))
        ss = min(1, max(0, s * sat * (1 + 0.15 * k if k < 0 else 1 - 0.05 * k)))
        rr, gg, bb = colorsys.hls_to_rgb(hh % 1.0, ll, ss)
        out.append((int(rr * 255), int(gg * 255), int(bb * 255), 255))
    return out


VOID = hx('0b0a0f')


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.mat = np.full((h, w), -1, np.int16)
        self.tone = np.zeros((h, w), np.float32)
        self.z = np.full((h, w), -1e9, np.float32)
        self.flat = np.zeros((h, w), bool)        # hand-shaded pixels: lighting pass leaves them alone
        self.sep = np.zeros((h, w), bool)         # parts that get a dark line where they overlap something
        self.glow = np.zeros((h, w), bool)        # emissive pixels: no shading, no darkening
        self.ramps = []
        self.names = {}
        self._z = 0.0

    # ---------------------------------------------------------------- materials
    def material(self, name, colours):
        if name in self.names:
            self.ramps[self.names[name]] = colours
        else:
            self.names[name] = len(self.ramps); self.ramps.append(colours)
        return name

    def mid(self, name):
        return (len(self.ramps[self.names[name]]) - 1) // 2

    # ---------------------------------------------------------------- writing
    def _write(self, mask, mat, tone, z=None, flat=False, sep=False, glow=False):
        if z is None:
            self._z += 1; z = self._z
        m = mask & (z >= self.z)
        mid = self.names[mat]
        self.mat[m] = mid
        self.tone[m] = tone if tone is not None else (len(self.ramps[mid]) - 1) / 2
        self.z[m] = z
        self.flat[m] = flat
        self.sep[m] = sep
        self.glow[m] = glow
        return z

    def _mask(self, fn):
        im = Image.new('L', (self.w, self.h), 0)
        fn(ImageDraw.Draw(im))
        return np.array(im) > 127

    def poly(self, pts, mat, tone=None, **k):
        pts = [tuple(map(float, p)) for p in pts]
        return self._write(self._mask(lambda d: d.polygon(pts, fill=255)), mat, tone, **k)

    def line(self, pts, mat, tone=None, width=1, **k):
        pts = [tuple(map(float, p)) for p in pts]
        return self._write(self._mask(lambda d: d.line(pts, fill=255, width=width)), mat, tone, **k)

    def ellipse(self, box, mat, tone=None, **k):
        return self._write(self._mask(lambda d: d.ellipse([float(b) for b in box], fill=255)), mat, tone, **k)

    def rect(self, box, mat, tone=None, **k):
        return self._write(self._mask(lambda d: d.rectangle([float(b) for b in box], fill=255)), mat, tone, **k)

    def px(self, x, y, mat, tone=None, **k):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            m = np.zeros((self.h, self.w), bool); m[y, x] = True
            return self._write(m, mat, tone, **k)

    def limb(self, a, b, w0, w1, mat, tone=None, **k):
        a, b = np.array(a, float), np.array(b, float)
        v = b - a; n = np.array([-v[1], v[0]]); n = n / (np.linalg.norm(n) + 1e-6)
        pts = [a + n * w0 / 2, b + n * w1 / 2, b - n * w1 / 2, a - n * w0 / 2]
        def fn(d):
            d.polygon([tuple(p) for p in pts], fill=255)
            d.ellipse([b[0] - w1 / 2 + .5, b[1] - w1 / 2 + .5, b[0] + w1 / 2 - .5, b[1] + w1 / 2 - .5], fill=255)
        return self._write(self._mask(fn), mat, tone, **k)

    def stamp(self, rows, x0, y0, legend, flip=False, z=None, flat=True):
        """rows of characters; legend: char -> (material, tone) or (material, tone, 'glow')."""
        if z is None:
            self._z += 1; z = self._z
        for j, row in enumerate(rows):
            for i, ch in enumerate(row[::-1] if flip else row):
                if ch in legend:
                    spec = legend[ch]
                    x, y = int(x0 + i), int(y0 + j)
                    if 0 <= x < self.w and 0 <= y < self.h and z >= self.z[y, x]:
                        self.mat[y, x] = self.names[spec[0]]; self.tone[y, x] = spec[1]; self.z[y, x] = z
                        self.flat[y, x] = flat; self.sep[y, x] = False
                        self.glow[y, x] = len(spec) > 2 and spec[2] == 'glow'
        return z

    def erase(self, mask):
        self.mat[mask] = -1; self.z[mask] = -1e9

    # ---------------------------------------------------------------- lighting + output
    def finish(self, outline=True, rim=True, light=True, rim_col=(255, 196, 120)):
        H, W = self.h, self.w
        filled = self.mat >= 0
        z = self.z
        def sh(a, dy, dx, fill):
            o = np.full_like(a, fill)
            ys = slice(max(dy, 0), H + min(dy, 0)); yd = slice(max(-dy, 0), H + min(-dy, 0))
            xs = slice(max(dx, 0), W + min(dx, 0)); xd = slice(max(-dx, 0), W + min(-dx, 0))
            o[ys, xs] = a[yd, xd]
            return o
        f_up, f_lt, f_rt, f_dn = (sh(filled, 1, 0, False), sh(filled, 0, 1, False), sh(filled, 0, -1, False), sh(filled, -1, 0, False))
        z_up, z_lt, z_rt, z_dn = (sh(z, 1, 0, -1e9), sh(z, 0, 1, -1e9), sh(z, 0, -1, -1e9), sh(z, -1, 0, -1e9))
        s_rt, s_dn = sh(self.sep, 0, -1, False), sh(self.sep, -1, 0, False)
        m_rt, m_dn = sh(self.mat, 0, -1, -1), sh(self.mat, -1, 0, -1)
        t = self.tone.copy()
        if light:
            lit = (~f_up | (z_up < z - 0.5)) | (~f_lt | (z_lt < z - 0.5))
            cast = f_up & (z_up > z + 0.5)                       # something in front just above: shadow
            far = (~f_rt | (z_rt < z - 0.5)) & ~lit
            # internal separation line on the shadow side of a front part over a back part
            seam = (self.sep & ((f_rt & (z_rt < z - 0.5)) | (f_dn & (z_dn < z - 0.5)))) & ((m_rt != self.mat) | self.sep)
            dt = lit.astype(np.float32) - cast.astype(np.float32) - far.astype(np.float32)
            shade = filled & ~self.flat & ~self.glow
            t[shade] += dt[shade]
            t[shade & seam] = np.minimum(t[shade & seam], 0)
        out = np.zeros((H, W, 4), np.float32)
        for mi, rp in enumerate(self.ramps):
            m = filled & (self.mat == mi)
            if not m.any(): continue
            idx = np.clip(np.round(t[m]).astype(int), 0, len(rp) - 1)
            out[m] = np.array(rp, np.float32)[idx]
        if rim:
            r = filled & ~f_lt & ~self.glow & ~self.flat
            out[r, :3] = out[r, :3] * 0.86 + np.array(rim_col, np.float32) * 0.14
        if outline:
            nb = sh(filled, 1, 0, False) | sh(filled, -1, 0, False) | sh(filled, 0, 1, False) | sh(filled, 0, -1, False)
            edge = nb & ~filled
            # colour each outline pixel from the darkest shade of the neighbouring material
            col = np.zeros((H, W, 3), np.float32); cnt = np.zeros((H, W), np.float32)
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                mm = sh(self.mat, dy, dx, -1); gg = sh(self.glow, dy, dx, False)
                for mi, rp in enumerate(self.ramps):
                    sel = edge & (mm == mi) & ~gg
                    col[sel] += np.array(rp[0][:3], np.float32); cnt[sel] += 1
            has = cnt > 0
            col[has] /= cnt[has][:, None]
            dark = np.array(VOID[:3], np.float32)
            out[edge & has, :3] = col[edge & has] * 0.38 + dark * 0.62
            out[edge & has, 3] = 255
            # glow-only edges (flames, sound) get no outline
        return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


# ---------------------------------------------------------------- post effects on finished RGBA frames
def flash(im, k=0.72, col=(236, 228, 214)):
    a = np.array(im).astype(np.float32); m = a[..., 3] > 0
    a[m, :3] = a[m, :3] * (1 - k) + np.array(col) * k
    return Image.fromarray(a.astype(np.uint8))


def fade(im, alpha):
    a = np.array(im); a[..., 3] = (a[..., 3] * alpha).astype(np.uint8); return Image.fromarray(a)


def dissolve(im, k, seed=0, col=None):
    """Remove a fraction k of pixels in a coarse 2x2 pattern, from the top down (turning to dust/ash)."""
    a = np.array(im).copy(); H, W = a.shape[:2]
    rng = np.random.default_rng(seed)
    noise = rng.random((H // 2 + 1, W // 2 + 1)).repeat(2, 0).repeat(2, 1)[:H, :W]
    yy = np.linspace(0, 1, H)[:, None]
    gone = noise * 0.7 + (1 - yy) * 0.3 < k
    a[gone & (a[..., 3] > 0), 3] = 0
    return Image.fromarray(a)


def glow(img, x, y, r, col, strength=0.5):
    a = np.array(img).astype(np.float32)
    H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    dist = np.sqrt((xx - x) ** 2 + (yy - y) ** 2) / r
    k = np.clip(1 - dist, 0, 1) ** 1.6
    k = np.floor(k * 4) / 4 * strength
    for c in range(3):
        a[..., c] = a[..., c] + (col[c] - a[..., c]) * k
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
