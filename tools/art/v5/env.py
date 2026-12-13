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
    nw = np.array(src)[..., :3].min(-1) < 236           # drop the white page around a captured image
    ys, xs = np.nonzero(nw)
    src = src.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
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


def build_prop(name, dst, colors=32):
    """A prop sprite redrawn by Gemini on magenta (art_src/env/gen_prop_<name>.png, from src_prop_<name>.png):
    keyed, fitted onto the original's opaque box (so anchors such as the door stay put) and pixelized."""
    orig = Image.open(dst).convert('RGBA')
    ob = orig.getchannel('A').getbbox()
    a = key_magenta(Image.open(os.path.join(ENV, f'gen_prop_{name}.png')).convert('RGBA'))
    a[(a[..., :3] > 235).all(-1), 3] = 0        # the page around the captured image
    a[..., 3] = np.where(a[..., 3] > 127, 255, 0)
    img = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    gb = img.getchannel('A').getbbox()
    img = img.crop(gb)
    sc = (ob[2] - ob[0]) / img.width
    pal = palette_from([img], sc, colors, contrast=1.0)
    px = pixelize2(img, sc, pal, ss=4, contrast=1.0)
    px = despeckle(px, 1).resize((ob[2] - ob[0], ob[3] - ob[1]), Image.NEAREST)
    out = Image.new('RGBA', orig.size, (0, 0, 0, 0))
    out.alpha_composite(px, (ob[0], ob[1]))
    out.save(dst)
    return out


def build_sheet(sheet, dst_dir, colors=24):
    """A sheet of small props redrawn on magenta (gen_<sheet>.png, layout in sheet_<sheet>.json): objects are
    split left to right by empty columns and each one is fitted onto its original's opaque box."""
    import json
    lay = json.load(open(os.path.join(ENV, f'{sheet}.json')))['items']
    a = key_magenta(Image.open(os.path.join(ENV, f'gen_{sheet}.png')).convert('RGBA'))
    a[(a[..., :3] > 235).all(-1), 3] = 0
    a[..., 3] = np.where(a[..., 3] > 127, 255, 0)
    cols = (a[..., 3] > 0).sum(0) > 0
    runs, x = [], 0
    while x < len(cols):
        if cols[x]:
            s = x
            while x < len(cols) and cols[x]:
                x += 1
            if x - s > 3:
                runs.append((s, x))
        x += 1
    names = sorted(lay, key=lambda n: lay[n][0])
    assert len(runs) == len(names), (runs, names)
    img = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    for (x0, x1), n in zip(runs, names):
        piece = img.crop((x0, 0, x1, img.height))
        piece = piece.crop(piece.getchannel('A').getbbox())
        dst = os.path.join(dst_dir, n + '.png')
        orig = Image.open(dst).convert('RGBA')
        ob = orig.getchannel('A').getbbox()
        sc = (ob[2] - ob[0]) / piece.width
        pal = palette_from([piece], sc, colors, contrast=1.0)
        px = pixelize2(piece, sc, pal, ss=4, contrast=1.0).resize((ob[2] - ob[0], ob[3] - ob[1]), Image.NEAREST)
        out = Image.new('RGBA', orig.size, (0, 0, 0, 0))
        out.alpha_composite(px, (ob[0], ob[1]))
        out.save(dst)


def build_front(area, out, colors=64):
    """near and fg redrawn together as one stacked sheet (src/gen_<area>_front.png: near on top, 16 px gap, fg)."""
    B = os.path.join(out, 'backgrounds', area)
    ls = [l for l in ('near', 'fg') if os.path.exists(os.path.join(B, l + '.png'))]
    sizes = [Image.open(os.path.join(B, l + '.png')).size for l in ls]
    W = sizes[0][0]
    H = sum(s[1] for s in sizes) + 16 * (len(ls) - 1)
    src = Image.open(os.path.join(ENV, f'gen_{area}_front.png')).convert('RGBA')
    nw = np.array(src)[..., :3].min(-1) < 236
    ys, xs = np.nonzero(nw)
    src = src.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    a = key_magenta(src)
    a[..., 3] = np.where(a[..., 3] > 127, 255, 0)
    img = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    sc = W / img.width
    pal = palette_from([img], sc, colors, contrast=1.0)
    px = pixelize2(img, sc, pal, ss=4, contrast=1.0, tw=0.3).resize((W, H), Image.NEAREST)
    y = 0
    for l, s in zip(ls, sizes):
        px.crop((0, y, W, y + s[1])).save(os.path.join(B, l + '.png'))
        print(area, l, s)
        y += s[1] + 16
