"""Overchurch v5 environment: Gemini redraws of background layers (art_src/env/gen_<area>_<layer>.png) -> 640x360 layers.

Each layer was sent to Gemini at 2x (art_src/env/src_*.png, transparent parts as flat magenta) and redrawn in a
more finished pixel-art style with the same layout. Here it is made horizontally seamless, keyed (magenta -> alpha),
and majority-vote pixelized back onto the game's 640x360 grid with its own palette.
usage: py env.py <assets/sprites> <area> [layers...]
"""
import os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from px import pixelize2, palette_from, despeckle   # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
ENV = os.path.join(ROOT, 'art_src', 'env')


def seamless(a, band):
    """Spread the difference between the first and last column over both edge bands, so the layer wraps
    without a seam and nothing moves."""
    a = a.copy(); W = a.shape[1]
    d = (a[:, :1] - a[:, -1:]) / 2
    w = (1 - np.arange(band) / band)[None, :, None]
    a[:, :band] -= d * w
    a[:, W - band:] += d * w[:, ::-1]
    return a


def key_magenta(img):
    a = np.array(img.convert('RGBA')).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mag = ((r - g) > 55) & ((b - g) > 55)
    if mag.mean() > 0.01:   # a keyed layer: also eat the purple fringe Gemini blends into the key colour
        from scipy import ndimage
        fringe = ((r - g) > 22) & ((b - g) > 22) & (abs(r - b) < 70)
        mag = ndimage.binary_dilation(mag, iterations=2) & (fringe | ndimage.binary_dilation(mag, iterations=1))
        mag |= ndimage.binary_dilation(mag, iterations=1) & fringe
    a[mag, 3] = 0
    return a


def match_tone(a, area, layer, k=0.6):
    """Pull the large-scale colour of an opaque layer back to the original one (Gemini drifts the mood)."""
    from scipy import ndimage
    ref = Image.open(os.path.join(ENV, f'src_{area}_{layer}.png')).convert('RGB').resize((a.shape[1], a.shape[0]))
    r = np.array(ref).astype(float)
    sg = a.shape[1] / 30
    for c in range(3):
        a[..., c] += k * (ndimage.gaussian_filter(r[..., c], sg) - ndimage.gaussian_filter(a[..., c], sg))
    return a


def build(area, layer, size, colors=40):
    src = Image.open(os.path.join(ENV, f'gen_{area}_{layer}.png')).convert('RGBA')
    a = key_magenta(src)
    if (a[..., 3] > 0).mean() > 0.97:
        a = match_tone(a, area, layer)
    band = int(a.shape[1] * 0.04)
    alpha = a[..., 3:4] > 0
    rgb = np.where(alpha, a, 0)
    a2 = seamless(np.concatenate([rgb[..., :3], a[..., 3:4]], -1), band)
    a2[..., 3] = np.where(a2[..., 3] > 127, 255, 0)
    img = Image.fromarray(a2.clip(0, 255).astype(np.uint8))
    sc = size[0] / img.width
    pal = palette_from([img], sc, colors, contrast=1.0)
    out = pixelize2(img, sc, pal, ss=4, contrast=1.0)
    out = despeckle(out, 1)
    if out.size != size:
        out = out.resize(size, Image.NEAREST)
    return out


if __name__ == '__main__':
    out, area = sys.argv[1], sys.argv[2]
    layers = sys.argv[3:] or ['far', 'mid']
    for ly in layers:
        dst = os.path.join(out, 'backgrounds', area, f'{ly}.png')
        size = Image.open(dst).size if os.path.exists(dst) else (640, 360)
        build(area, ly, size, colors=48 if ly == 'far' else 40).save(dst)
        print(area, ly, size)
