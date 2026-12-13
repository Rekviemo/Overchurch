"""Overchurch v5: turn painted concept art (AI-generated pose sheets on a flat white background) into game pixel art.

Pipeline per character:
  key()      flood-fill the flat background away from the borders (keeps light colours inside the figure)
  split()    cut a pose sheet into separate poses by empty columns
  pixelize() downscale with area averaging, hard alpha, contrast, then
  quantize() one shared limited palette for every frame of a character (so frames do not flicker)
  outline()  1 px sel-out outline, darker than the edge colour, plus removal of lone pixels
The concept files live in art_src/concepts; the scripts that cut poses into animations are bosses5.py / foes5.py.
"""
import numpy as np
from PIL import Image, ImageFilter, ImageEnhance
from scipy import ndimage


def key(img, tol=38, bg=None):
    a = np.array(img.convert('RGB')).astype(np.int16)
    H, W = a.shape[:2]
    if bg is None:
        edge = np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]])
        bg = np.median(edge, axis=0)
    bg = np.array(bg, np.float32)
    d = np.abs(a - bg).max(axis=2)
    near = d < tol
    lab, _ = ndimage.label(near)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bgm = np.isin(lab, list(border))
    # enclosed background holes (between gear teeth, under arms): large near-white blobs
    pure = d < 12                                   # enclosed holes must be the pure background colour
    lab2, n2 = ndimage.label(pure)
    sizes = ndimage.sum(pure, lab2, range(1, n2 + 1))
    holes = [i + 1 for i, s in enumerate(sizes) if s > 80]
    bgm |= np.isin(lab2, holes)
    # soft alpha on the edge band, colour un-mixed from the white background (no light fringe)
    edge = ndimage.binary_dilation(bgm, iterations=2) & ~bgm
    alpha = np.where(bgm, 0.0, 1.0)
    alpha[edge] = np.clip((d[edge] - tol * 0.5) / 90.0, 0, 1)
    rgb = a.astype(np.float32)
    al3 = np.maximum(alpha[..., None], 1e-3)
    rgb = np.where(edge[..., None], (rgb - (1 - al3) * bg) / al3, rgb)
    out = np.dstack([np.clip(rgb, 0, 255), alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')


def calm(img, size=5):
    """Flatten painterly hatching before downscaling (median on colour, alpha untouched).
    Transparent pixels first take the colour of the nearest opaque one, so the white key does not leak in."""
    a = np.array(img)
    tr = a[..., 3] < 128
    if tr.any():
        _, (iy, ix) = ndimage.distance_transform_edt(tr, return_indices=True)
        a = a.copy(); a[..., :3] = a[iy, ix, :3]
    rgb = Image.fromarray(a[..., :3]).filter(ImageFilter.MedianFilter(size))
    return Image.merge('RGBA', (*rgb.split(), img.split()[3]))


def split(img, grow=3, min_frac=0.05):
    """Separate poses as connected blobs (a raised weapon may overlap another pose's columns)."""
    A = np.array(img)
    al = A[..., 3] > 0
    lab, n = ndimage.label(ndimage.binary_dilation(al, iterations=grow))
    sizes = ndimage.sum(al, lab, range(1, n + 1))
    big = [i + 1 for i, s in enumerate(sizes) if s > sizes.max() * min_frac]
    cent = {b: ndimage.center_of_mass(al, lab, b) for b in big}
    own = np.zeros(al.shape, np.int32)
    for i in range(1, n + 1):
        if i in big: own[lab == i] = i
        else:  # small debris: give to the nearest pose
            c = ndimage.center_of_mass(al, lab, i)
            j = min(big, key=lambda b: (cent[b][0] - c[0]) ** 2 + (cent[b][1] - c[1]) ** 2)
            own[lab == i] = j
    out = []
    for b in sorted(big, key=lambda b: cent[b][1]):
        m = (own == b) & al
        B = A.copy(); B[~m, 3] = 0
        part = Image.fromarray(B, 'RGBA'); bb = part.getbbox()
        out.append((bb[0], part.crop(bb), (bb[0], bb[1])))
    return out


def pixelize(img, scale, contrast=1.12, sharpen=True):
    """scale: output px per source px. Area-average colours, premultiplied so the white key does not bleed."""
    w, h = max(1, round(img.width * scale)), max(1, round(img.height * scale))
    a = np.array(img).astype(np.float32) / 255
    pm = a.copy(); pm[..., :3] *= a[..., 3:4]
    big = Image.fromarray((pm * 255).astype(np.uint8), 'RGBA')
    small = np.array(big.resize((w, h), Image.BOX)).astype(np.float32) / 255
    al = small[..., 3]
    rgb = small[..., :3] / np.maximum(al[..., None], 1e-4)
    mask = al > 0.5
    rgb = np.clip(rgb, 0, 1)
    out = np.dstack([rgb * 255, mask * 255]).astype(np.uint8)
    im = Image.fromarray(out, 'RGBA')
    if contrast != 1:
        rgbim = ImageEnhance.Contrast(im.convert('RGB')).enhance(contrast)
        if sharpen: rgbim = rgbim.filter(ImageFilter.UnsharpMask(radius=1, percent=60, threshold=2))
        im = Image.merge('RGBA', (*rgbim.split(), im.split()[3]))
    return im


def palette_of(frames, n=32):
    """Shared palette from all frames (opaque pixels only)."""
    px = np.concatenate([np.array(f)[np.array(f)[..., 3] > 0][:, :3] for f in frames])
    strip = Image.fromarray(px.reshape(1, -1, 3).astype(np.uint8), 'RGB')
    q = strip.quantize(colors=n, method=Image.MEDIANCUT, kmeans=4)
    pal = np.array(q.getpalette()[:n * 3]).reshape(-1, 3)
    return pal


def quantize(img, pal):
    a = np.array(img)
    m = a[..., 3] > 0
    rgb = a[m][:, :3].astype(np.float32)
    # perceptual-ish weights
    w = np.array([0.30, 0.59, 0.11]) * 3
    d = (((rgb[:, None, :] - pal[None, :, :]) ** 2) * w).sum(axis=2)
    a = a.copy()
    a[m, :3] = pal[d.argmin(axis=1)]
    return Image.fromarray(a, 'RGBA')


def outline(img, k=0.45, void=(11, 10, 15)):
    a = np.array(img).astype(np.float32)
    al = a[..., 3] > 0
    # remove lone opaque pixels
    n = ndimage.convolve(al.astype(int), np.ones((3, 3)), mode='constant') - al
    al &= n > 0
    a[~al, 3] = 0
    H, W = al.shape
    col = np.zeros((H, W, 3)); cnt = np.zeros((H, W))
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        sh = np.roll(np.roll(al, dy, 0), dx, 1)
        shc = np.roll(np.roll(a[..., :3], dy, 0), dx, 1)
        e = sh & ~al
        col[e] += shc[e]; cnt[e] += 1
    e = cnt > 0
    col[e] /= cnt[e][:, None]
    a[e, :3] = col[e] * k + np.array(void) * (1 - k)
    a[e, 3] = 255
    # darken the inner edge on the far (right/bottom) side for a firmer silhouette
    return Image.fromarray(a.astype(np.uint8), 'RGBA')


def place(frame_w, frame_h, sprite, foot_x, foot_y, anchor):
    """Paste sprite so that its anchor (x,y in sprite px) lands on (foot_x, foot_y) of an empty frame."""
    f = Image.new('RGBA', (frame_w, frame_h), (0, 0, 0, 0))
    f.alpha_composite(sprite, (int(round(foot_x - anchor[0])), int(round(foot_y - anchor[1]))))
    return f


def pixelize2(img, scale, pal=None, ss=3, mode_k=3, contrast=1.15, sat=1.0, tw=0.8):
    """Cleaner pixelization: smooth downscale to ss x target, map to the palette, clean speckles with a
    mode filter, then majority-vote each ss x ss block down to one pixel. Gives flat clusters instead of noise."""
    W, H = max(1, round(img.width * scale)), max(1, round(img.height * scale))
    a = np.array(img).astype(np.float32) / 255
    pm = a.copy(); pm[..., :3] *= a[..., 3:4]
    mid = np.array(Image.fromarray((pm * 255).astype(np.uint8), 'RGBA').resize((W * ss, H * ss), Image.LANCZOS)).astype(np.float32) / 255
    al = mid[..., 3]
    rgb = np.clip(mid[..., :3] / np.maximum(al[..., None], 1e-3), 0, 1) * 255
    rgbim = Image.fromarray(rgb.astype(np.uint8), 'RGB')
    if contrast != 1: rgbim = ImageEnhance.Contrast(rgbim).enhance(contrast)
    if sat != 1: rgbim = ImageEnhance.Color(rgbim).enhance(sat)
    rgb = np.array(rgbim).astype(np.float32)
    if pal is None: return Image.fromarray(np.dstack([rgb, (al > 0.5) * 255]).astype(np.uint8), 'RGBA')
    w = np.array([0.30, 0.59, 0.11]) * 3
    flat = rgb.reshape(-1, 3)
    idx = np.empty(len(flat), np.int32)
    for s in range(0, len(flat), 20000):
        d = (((flat[s:s + 20000, None, :] - pal[None]) ** 2) * w).sum(2); idx[s:s + 20000] = d.argmin(1)
    idx = idx.reshape(H * ss, W * ss)
    idx[al < 0.5] = -1
    # majority vote per block (transparent counts as a colour too)
    blk = idx.reshape(H, ss, W, ss).transpose(0, 2, 1, 3).reshape(H, W, ss * ss) + 1
    n = len(pal) + 1
    counts = np.zeros((H, W, n), np.int32)
    for k in range(ss * ss):
        np.add.at(counts, (np.arange(H)[:, None], np.arange(W)[None, :], blk[..., k]), 1)
    # transparency must win clearly to cut a pixel (keeps thin lines like ropes and chains)
    counts[..., 0] = (counts[..., 0] * tw).astype(np.int32)
    out_i = counts.argmax(2) - 1
    out = np.zeros((H, W, 4), np.uint8)
    m = out_i >= 0
    out[m, :3] = pal[out_i[m]]; out[m, 3] = 255
    return Image.fromarray(out, 'RGBA')


def palette_from(imgs, scale, n=20, ss=3, contrast=1.15, sat=1.0):
    smooth = [pixelize2(i, scale, None, ss, contrast=contrast, sat=sat) for i in imgs]
    return palette_of(smooth, n)


def despeckle(img, passes=2):
    """Replace pixels that match none of their 4 neighbours with the most common neighbour colour."""
    a = np.array(img).copy()
    H, W = a.shape[:2]
    for _ in range(passes):
        key_ = (a[..., 0].astype(np.int64) << 24) | (a[..., 1].astype(np.int64) << 16) | (a[..., 2].astype(np.int64) << 8) | a[..., 3]
        key_[a[..., 3] == 0] = -1
        out = a.copy()
        for y in range(1, H - 1):
            for x in range(1, W - 1):
                k = key_[y, x]
                if k < 0: continue
                nb = [key_[y - 1, x], key_[y + 1, x], key_[y, x - 1], key_[y, x + 1]]
                if k in nb: continue
                vals, cnt = np.unique([n for n in nb if n >= 0], return_counts=True)
                if len(vals) and cnt.max() >= 2:
                    v = vals[cnt.argmax()]
                    yy, xx = [(y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)][nb.index(v)]
                    out[y, x] = a[yy, xx]
        a = out
    return Image.fromarray(a)


def stylize(img, scale, n=12, sat=1.0, contrast=1.2, smooth=0.5, ol=0.18, passes=2):
    """The shared 'Overchurch' level: painterly detail flattened, small palette, clean clusters, dark outline."""
    k = max(3, int(round(smooth / scale)) | 1)          # median window ~ half an output pixel... per smooth
    src = calm(img, min(k, 15))
    pal = palette_from([src], scale, n, contrast=contrast, sat=sat)
    im = pixelize2(src, scale, pal, ss=4, contrast=contrast, sat=sat)
    im = despeckle(im, passes)
    return outline(im, k=ol)
