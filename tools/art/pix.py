"""Overchurch pixel-art toolkit: palette, helpers, procedural hero."""
import numpy as np
from PIL import Image, ImageDraw

def hx(s, a=255):
    s = s.lstrip('#')
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)

# GDD 11.1: muted greys/blacks, cold blues, faded gold, dark burgundy, warm candlelight
PAL = {
    'K': hx('0d0c11'),  # outline / void
    'D': hx('1c1a23'),
    'G': hx('2e2c38'),
    'g': hx('474452'),
    'l': hx('6e6a7a'),
    'L': hx('9c96a3'),
    'W': hx('d6cfc2'),  # bone
    'B0': hx('0f1622'), 'B1': hx('172233'), 'B2': hx('23334a'), 'B3': hx('35506b'), 'B4': hx('56778f'), 'B5': hx('8aa6b8'),
    'R0': hx('2a1117'), 'R1': hx('44191f'), 'R2': hx('662630'), 'R3': hx('8a3a3f'),
    'Y0': hx('4a3b22'), 'Y1': hx('7a6236'), 'Y2': hx('a88a4e'), 'Y3': hx('d1b574'),
    'O1': hx('e39a45'), 'O2': hx('f4c56a'), 'O3': hx('fff0c2'),
    'S1': hx('6e4c3f'), 'S2': hx('a07560'), 'S3': hx('c29a7e'),
    # hero cloak (darker, per author's request 2026-12-09)
    'H0': hx('100e0f'), 'H1': hx('1a1718'), 'H2': hx('252122'), 'H3': hx('332d2c'), 'H4': hx('4a413c'),
    'M0': hx('2b241f'), 'M1': hx('3f352d'), 'M2': hx('564939'), 'M3': hx('6f5f4a'), 'M4': hx('8a7a60'),
}

def canvas(w, h, fill=(0, 0, 0, 0)):
    return Image.new('RGBA', (w, h), fill)

def outline(img, col=PAL['K']):
    a = np.array(img)
    op = a[..., 3] > 0
    n = np.zeros_like(op)
    n[1:, :] |= op[:-1, :]; n[:-1, :] |= op[1:, :]
    n[:, 1:] |= op[:, :-1]; n[:, :-1] |= op[:, 1:]
    edge = n & ~op
    a[edge] = col
    return Image.fromarray(a)

def hero(h=40, phase=None, pose='idle'):
    """Hooded traveller, facing right. h = sprite height in px (incl. outline).
    phase: walk phase 0..1 for leg/staff swing; None = idle."""
    W = int(h * 0.8) + 4
    im = canvas(W, h)
    d = ImageDraw.Draw(im)
    s = h / 40.0
    def S(v): return int(round(v * s))
    cx = W // 2 - S(1)
    top = 1
    # legs
    swing = 0 if phase is None else np.sin(phase * 2 * np.pi)
    legy0, legy1 = top + S(29), h - 2
    for i, (sx, col) in enumerate([(-1, 'M0'), (1, 'G')]):
        off = int(round(sx * swing * S(3)))
        x = cx + S(-2 + i * 3) + off
        d.rectangle([x, legy0, x + max(1, S(2)), legy1], fill=PAL[col])
        d.rectangle([x, legy1 - max(1, S(2)), x + max(1, S(3)), legy1], fill=PAL['D'])  # boot
    # cloak body (trapezoid) with ragged hem
    bt, bb = top + S(11), top + S(29)
    poly = [(cx - S(4), bt), (cx + S(4), bt), (cx + S(6), bb), (cx - S(7), bb)]
    d.polygon(poly, fill=PAL['M2'])
    for k in range(-S(6), S(6), max(1, S(3))):
        d.point((cx + k, bb + 1), fill=PAL['M2'])
    # satchel on back
    d.rectangle([cx - S(8), top + S(18), cx - S(4), top + S(23)], fill=PAL['M1'])
    d.line([cx - S(6), top + S(19), cx + S(3), top + S(12)], fill=PAL['M0'])
    # scarf
    d.rectangle([cx - S(4), top + S(10), cx + S(4), top + S(12)], fill=PAL['R2'])
    d.polygon([(cx - S(4), top + S(12)), (cx - S(7), top + S(18)), (cx - S(5), top + S(18)), (cx - S(2), top + S(12))], fill=PAL['R1'])
    # hood
    d.ellipse([cx - S(4), top + S(1), cx + S(5), top + S(11)], fill=PAL['M2'])
    d.polygon([(cx - S(3), top + S(2)), (cx - S(7), top + S(8)), (cx - S(3), top + S(9))], fill=PAL['M2'])
    d.polygon([(cx + S(5), top + S(5)), (cx + S(7), top + S(11)), (cx + S(2), top + S(11))], fill=PAL['M2'])
    # face opening (shadowed, sliver of skin)
    d.ellipse([cx + S(1), top + S(3), cx + S(6), top + S(10)], fill=PAL['D'])
    d.rectangle([cx + S(4), top + S(6), cx + S(5), top + S(9)], fill=PAL['S2'])
    d.point((cx + S(5), top + S(6)), fill=PAL['S3'])
    # arm + hand holding staff
    sw = 0 if phase is None else int(round(np.cos(phase * 2 * np.pi) * S(1)))
    hx_ = cx + S(6) + sw
    d.line([cx + S(2), top + S(14), hx_, top + S(19)], fill=PAL['M1'], width=max(1, S(2)))
    # staff
    d.line([hx_ + S(1), top + S(4), hx_ + S(1) + sw, h - 2], fill=PAL['Y1'], width=max(1, S(1.2)))
    d.point((hx_ + S(1), top + S(4)), fill=PAL['Y2'])
    d.rectangle([hx_, top + S(18), hx_ + S(1), top + S(20)], fill=PAL['S2'])
    a = np.array(im)
    # shading: rim light from upper-left, shadow on right side of cloak
    op = a[..., 3] > 0
    cloak = np.all(a[..., :3] == PAL['M2'][:3], axis=-1)
    left_open = np.zeros_like(op); left_open[:, 1:] = ~op[:, :-1]; left_open[:, 0] = True
    up_open = np.zeros_like(op); up_open[1:, :] = ~op[:-1, :]; up_open[0, :] = True
    right_open = np.zeros_like(op); right_open[:, :-1] = ~op[:, 1:]
    a[cloak & (left_open | up_open)] = PAL['M4']
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    a[cloak & ~left_open & ~up_open & (xx > cx + S(2))] = PAL['M1']
    a[cloak & right_open] = PAL['M0']
    # fold lines in cloak
    for fx in (cx - S(3), cx + S(1)):
        for y in range(top + S(17), bb, 1):
            if 0 <= fx < W and cloak[y, fx]:
                a[y, fx] = PAL['M1']
    im = Image.fromarray(a)
    return outline(im)

def glow(img, x, y, r, col, strength=0.55):
    """Additive soft warm light (kept in palette-ish via quantized rings)."""
    a = np.array(img).astype(np.float32)
    H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    dist = np.sqrt((xx - x) ** 2 + (yy - y) ** 2) / r
    k = np.clip(1 - dist, 0, 1) ** 1.6
    k = np.floor(k * 5) / 5 * strength  # banded, pixel-art friendly
    for c in range(3):
        a[..., c] = a[..., c] + (col[c] - a[..., c]) * k
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
