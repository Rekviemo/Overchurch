"""Parts III-IV: still_gardens (+ivel), eternal_nave, the_exit, epilogue_oasis; boss portraits (singer, archivist).
Every Time-area asset that changes after the Seal of Time has an *_after variant.

usage: python3 part3.py <out_sprites_dir>
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline, hx
from scene import lancet_mask
from mech import write_sheet
from npc import shade_pass
import deco
from deco import chain, rim_light, SIL, SIL2, grass
from archive import tint, shade, limb, tileset as arch_tileset

P = PAL
W, H = 640, 360
for k, v in {'V0': '1b211e', 'V1': '29322c', 'V2': '3b463c', 'V3': '55604f', 'V4': '737a62',
             'A0': '3a2a1a', 'A1': '5a4128', 'A2': '7a5a36', 'A3': '9c7a4c'}.items():
    P.setdefault(k, hx(v))
GLASS = [hx('12302c'), hx('1d4a40'), hx('2c6b58'), hx('4a9a7a'), hx('8fd0b0'), hx('d8f4e6')]  # green glass leaves
AUTUMN = [hx('3b1d12'), hx('6a3418'), hx('9a5a22'), hx('c58a34'), hx('e2b456'), hx('f6dd92')]
VAULT = [hx('0c1416'), hx('142024'), hx('1d2e31'), hx('2a4040'), hx('3d5654'), hx('5a7470')]

# ---------------------------------------------------------------- trees

def canopy(img, cx, cy, r, seed, ramp, glassy):
    rng = np.random.default_rng(seed)
    a = np.array(img); Hh, Ww = a.shape[:2]
    yy, xx = np.mgrid[0:Hh, 0:Ww]
    blobs = [(cx + rng.normal(0, r * 0.45), cy + rng.normal(0, r * 0.3), r * (0.45 + rng.random() * 0.35)) for _ in range(9)]
    for bx, by, br in blobs:
        dist = np.sqrt((xx - bx) ** 2 + ((yy - by) * 1.25) ** 2)
        m = dist < br
        # light from upper left: shade by offset
        t = np.clip(((xx - bx) * 0.6 + (yy - by)) / br, -1, 1)
        idx = np.clip((2.6 - t * 2).astype(int), 0, 4)
        for i in range(5):
            mm = m & (idx == i)
            a[mm] = ramp[i]
    # leaf texture: small crescents
    m = a[..., 3] > 0
    ys, xs = np.where(m & (yy > cy - r * 1.4) & (yy < cy + r * 1.2) & (np.abs(xx - cx) < r * 1.6))
    for k in range(0, len(ys), 7):
        y, x = ys[k], xs[k]
        if rng.random() < 0.5:
            a[y, x] = ramp[min(5, int(rng.integers(3, 6)))] if glassy else ramp[int(rng.integers(1, 5))]
    img2 = Image.fromarray(a)
    if glassy:  # glints: the leaves look like green glass
        d = ImageDraw.Draw(img2)
        for _ in range(int(r * 0.9)):
            x, y = cx + rng.normal(0, r * 0.6), cy + rng.normal(0, r * 0.45)
            if 0 <= int(x) < Ww and 0 <= int(y) < Hh and a[int(y), int(x), 3]:
                d.point((x, y), fill=GLASS[5]); d.point((x + 1, y + 1), fill=GLASS[4])
    return img2

def trunk(d, x, base, h, w, seed, col=('M0', 'M1', 'M2', 'M3')):
    rng = np.random.default_rng(seed)
    c0, c1, c2, c3 = (P[c] for c in col)
    top = base - h
    for y in range(top, base + 1):
        t = (y - top) / h
        ww = w * (0.55 + 0.45 * t ** 3) + (w * 0.9 * max(0, t - 0.9) * 10)
        xo = int(3 * math.sin(y * 0.03 + seed))
        d.line([x - ww / 2 + xo, y, x + ww / 2 + xo, y], fill=c1)
        d.point((x - ww / 2 + xo + 1, y), fill=c3); d.point((x - ww / 2 + xo + 2, y), fill=c2)
        d.point((x + ww / 2 + xo - 1, y), fill=c0)
        if rng.random() < 0.1: d.line([x - ww / 4 + xo, y, x - ww / 4 + xo, y + 3], fill=c0)
    # branches into the canopy
    for s in (-1, 1):
        d.line([x, top + h * 0.15, x + s * w * 1.8, top - h * 0.12], fill=c1, width=max(1, w // 4))

def garden_tree(img, x, base, h, seed, after):
    d = ImageDraw.Draw(img)
    trunk(d, x, base, h, max(6, h // 9), seed)
    return canopy(img, x, base - h - h * 0.08, h * 0.42, seed, AUTUMN if after else GLASS, not after)

# ---------------------------------------------------------------- STILL GARDENS

def gardens_far(after):
    far = canvas(W, H, VAULT[1]); a = np.array(far)
    for y in range(H):
        a[y] = VAULT[min(4, 1 + y * 4 // H)] if y > H * 0.6 else VAULT[1 + (y > H * 0.25)]
    far = Image.fromarray(a); d = ImageDraw.Draw(far)
    # vault ribs + hanging lamp of cold light (the "sky" of the hall)
    for x in range(-200, W + 200, 64):
        d.line([x, H * 0.5, W / 2 + (x - W / 2) * 0.35, 0], fill=VAULT[2], width=2)
    for x in range(0, W, 128):
        m = lancet_mask(H, W, x + 30, x + 98, 140, 330)
        a = np.array(far); a[m] = VAULT[2]; far = Image.fromarray(a)
    # distant trees: silhouettes
    rng = np.random.default_rng(4)
    for k in range(14):
        x = int(rng.integers(0, W)); hh = int(rng.integers(70, 130))
        far = garden_tree(far, x, 300, hh, 100 + k, after)
    far = tint(far, VAULT[2], 0.55)
    far = glow(far, W // 2, 20, 260, VAULT[5], 0.25)
    return far

def gardens_mid(after):
    mid = canvas(W, H); d = ImageDraw.Draw(mid)
    # stone planters along the path
    for x0 in (30, 250, 470):
        d.rectangle([x0, 286, x0 + 140, 318], fill=P['g']); d.rectangle([x0 - 4, 280, x0 + 144, 288], fill=P['l'])
        d.line([x0 - 4, 280, x0 + 144, 280], fill=P['L'])
        for bx in range(x0 + 8, x0 + 140, 22): d.rectangle([bx, 294, bx + 14, 312], outline=P['G'])
        if after:
            d.line([x0 + 30, 288, x0 + 36, 300], fill=P['G']); d.line([x0 + 36, 300, x0 + 33, 312], fill=P['G'])
    for i, (x, h) in enumerate(((100, 170), (320, 200), (540, 180))):
        mid = garden_tree(mid, x, 282, h, 10 + i, after)
    d = ImageDraw.Draw(mid)
    # trimmed hedges, glass-like
    for x0 in (30, 250, 470):
        for bx in range(x0 + 4, x0 + 136, 14):
            col = AUTUMN if after else GLASS
            d.ellipse([bx, 268, bx + 16, 284], fill=col[2]); d.ellipse([bx + 2, 268, bx + 12, 278], fill=col[3]); d.point((bx + 4, 271), fill=col[5])
    if after:  # fallen leaves on planters' rims and the ground line
        rng = np.random.default_rng(91)
        for _ in range(240):
            x = int(rng.integers(0, W)); y = int(rng.choice([279, 280, 316, 317, 318]))
            d.point((x, y), fill=AUTUMN[int(rng.integers(2, 6))])
    return deco.outline_soft(mid)

def gardens_near(after):
    near = canvas(W, H); d = ImageDraw.Draw(near)
    rng = np.random.default_rng(55)
    # hanging vines from the vault (glass beads before, dry after)
    for x in range(10, W, 46):
        ln = int(rng.integers(40, 120))
        for y in range(0, ln):
            xx = x + int(2 * math.sin(y * 0.15 + x))
            d.point((xx, y), fill=(AUTUMN if after else GLASS)[1])
            if y % 7 == 0: d.point((xx + 1, y), fill=(AUTUMN if after else GLASS)[3 if after else 4])
    if after:  # leaves frozen mid-fall are now actually falling: scattered leaves in the air
        for _ in range(60):
            x, y = int(rng.integers(0, W)), int(rng.integers(60, 300))
            c = AUTUMN[int(rng.integers(2, 6))]
            d.point((x, y), fill=c); d.point((x + 1, y + (1 if rng.random() < 0.5 else -1)), fill=c)
    else:      # leaves hanging in the air, perfectly still, with a glint
        for _ in range(30):
            x, y = int(rng.integers(0, W)), int(rng.integers(80, 260))
            d.point((x, y), fill=GLASS[3]); d.point((x + 1, y), fill=GLASS[5])
    return near

def gardens_fg(after):
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    grass(d, 0, 180, H, 4, 22, 61, [SIL, SIL2]); grass(d, 470, W, H, 4, 18, 62, [SIL, SIL2])
    # big tree trunk at the left edge with a branch overhead
    d.polygon([(0, 0), (34, 0), (30, 120), (40, H), (0, H)], fill=SIL)
    d.line([20, 40, 200, 10], fill=SIL, width=8); d.line([120, 26, 170, 50], fill=SIL, width=3)
    rng = np.random.default_rng(63)
    if after:
        for _ in range(40):
            x = int(rng.integers(0, W)); d.point((x, H - 1 - int(rng.integers(0, 3))), fill=AUTUMN[0])
    return rim_light(fg, hx('20403a') if not after else hx('4a2a14'), 'top')

def gardens_props():
    pr = {}
    # stone bench
    im = canvas(44, 18); d = ImageDraw.Draw(im)
    d.rectangle([0, 4, 43, 8], fill=P['l']); d.line([0, 4, 43, 4], fill=P['L'])
    for x in (4, 34): d.rectangle([x, 9, x + 6, 17], fill=P['g'])
    pr['garden_bench'] = outline(im)
    # dry fountain basin with a ring sculpture
    for after in (False, True):
        im = canvas(56, 44); d = ImageDraw.Draw(im)
        d.ellipse([2, 26, 53, 43], fill=P['g']); d.ellipse([6, 28, 49, 38], fill=P['G'] if after else hx('2c4a50'))
        if not after:
            d.line([10, 33, 46, 33], fill=hx('5a8a90'))  # still water, perfectly flat
        d.rectangle([24, 10, 31, 32], fill=P['l']); deco.rings_sigil(d, 28, 8, 4, P['L'])
        if after: d.line([18, 34, 26, 40], fill=P['D']); d.point((30, 36), fill=AUTUMN[3]); d.point((36, 35), fill=AUTUMN[4])
        pr['fountain' + ('_after' if after else '')] = outline(im)
    # single glass leaf / yellow leaf (pickup or decor)
    for n, ramp in (('leaf_glass', GLASS), ('leaf_yellow', AUTUMN)):
        im = canvas(12, 12); d = ImageDraw.Draw(im)
        d.polygon([(1, 10), (4, 4), (10, 1), (8, 7)], fill=ramp[3]); d.line([1, 10, 9, 2], fill=ramp[2]); d.point((6, 3), fill=ramp[5])
        pr[n] = outline(im)
    # potted sapling (before/after)
    for after in (False, True):
        im = canvas(20, 32); d = ImageDraw.Draw(im)
        d.polygon([(4, 22), (16, 22), (14, 31), (6, 31)], fill=P['A1']); d.line([4, 22, 16, 22], fill=P['A3'])
        d.line([10, 22, 10, 8], fill=P['M1'])
        col = AUTUMN if after else GLASS
        for (x, y) in ((6, 8), (13, 6), (9, 3), (14, 12), (5, 13)):
            d.ellipse([x - 3, y - 2, x + 3, y + 2], fill=col[3]); d.point((x - 1, y - 1), fill=col[5])
        pr['sapling' + ('_after' if after else '')] = outline(im)
    return pr

def ivel_frame(mode='snip', k=0, breathe=0, nod=0, bob=0):
    """Gardener Ivel, ~50: sturdy, grey-green dress, leather apron, shears on the belt, wide straw hat."""
    im = canvas(32, 48); d = ImageDraw.Draw(im)
    g = 45 - bob; top = 9 + breathe
    hx_ = 14
    # dress
    d.polygon([(9, top + 10), (20, top + 10), (22, top + 20), (24, g), (6, g), (8, top + 20)], fill=P['V3'])
    d.line([9, top + 11, 7, g - 1], fill=P['V4'])
    for fx in (11, 16, 21): d.line([fx, top + 22, fx + (fx - 15) // 4, g - 1], fill=P['V2'])
    # leather apron
    d.polygon([(12, top + 12), (20, top + 12), (22, g - 4), (12, g - 4)], fill=P['A2']); d.line([12, top + 12, 12, g - 4], fill=P['A3'])
    d.line([13, top + 20, 22, top + 20], fill=P['A1']); d.rectangle([15, top + 22, 19, top + 26], outline=P['A1'])  # pocket
    # shears on the belt (back side)
    d.line([9, top + 20, 7, top + 28], fill=P['l']); d.line([10, top + 20, 9, top + 28], fill=P['L']); d.ellipse([7, top + 17, 11, top + 20], outline=P['A1'])
    d.rectangle([8, g, 24, g], fill=P['V1'])
    d.rectangle([9, g + 1, 13, g + 2], fill=P['A0']); d.rectangle([18, g + 1, 22, g + 2], fill=P['A0'])
    # back arm
    limb(d, (10, top + 12), (9, top + 21), P['V2'], 3); d.point((9, top + 22), fill=P['S2'])
    # head + wide straw hat
    hy = top - 1 + nod
    d.ellipse([hx_ - 4, hy, hx_ + 4, hy + 9], fill=P['S3'])
    d.point((hx_ + 3, hy + 5), fill=P['K']); d.line([hx_ + 1, hy + 7, hx_ + 3, hy + 7], fill=P['S1']); d.point((hx_ + 4, hy + 6), fill=P['S1'])
    d.polygon([(hx_ - 5, hy + 3), (hx_ - 2, hy + 3), (hx_ - 2, hy + 9), (hx_ - 5, hy + 8)], fill=P['l'])  # grey hair at the back
    d.ellipse([hx_ - 11, hy + 1, hx_ + 11, hy + 5], fill=P['Y2']); d.line([hx_ - 10, hy + 3, hx_ + 10, hy + 3], fill=P['Y3'])
    d.chord([hx_ - 5, hy - 4, hx_ + 5, hy + 4], 180, 360, fill=P['Y2']); d.line([hx_ - 5, hy, hx_ + 5, hy], fill=P['Y0'])
    d.line([hx_ - 4, hy - 2, hx_ + 1, hy - 3], fill=P['Y3'])
    d.rectangle([hx_ - 1, hy + 9, hx_ + 2, top + 10], fill=P['S2'])
    # front arm
    sh = (18, top + 12)
    if mode == 'snip':
        # raises the shears to a leaf; k: 0 reach, 1 snip, 2 leaf falls, 3 leaf regrows
        el, ha = (22, top + 15), (26, top + 10 - (1 if k == 1 else 0))
        limb(d, sh, el, P['V3'], 3); limb(d, el, ha, P['S2'], 2)
        d.line([ha[0], ha[1], ha[0] + 3, ha[1] - 3], fill=P['L']); d.line([ha[0], ha[1], ha[0] + 4, ha[1] - (1 if k == 1 else 2)], fill=P['l'])
        # the leaf on a twig at the hand
        lx, ly = 29, top + 5
        d.line([31, 0, 30, ly], fill=P['M1'])
        if k in (0, 1, 3): d.polygon([(lx - 2, ly + 2), (lx, ly - 1), (lx + 2, ly + 2)], fill=GLASS[3]); d.point((lx, ly), fill=GLASS[5])
        if k == 2: d.point((lx - 2, ly + 8), fill=GLASS[3]); d.point((lx - 1, ly + 9), fill=GLASS[4])
    elif mode == 'leaf':
        el, ha = (21, top + 18), (25, top + 18)
        limb(d, sh, el, P['V3'], 3); limb(d, el, ha, P['S2'], 2)
        d.line([ha[0] - 1, ha[1], ha[0] + 2, ha[1]], fill=P['S3'])
        d.polygon([(ha[0] - 1, ha[1] - 1), (ha[0] + 2, ha[1] - 4), (ha[0] + 3, ha[1] - 1)], fill=AUTUMN[3]); d.point((ha[0] + 1, ha[1] - 3), fill=AUTUMN[5])
    else:
        limb(d, sh, (19, top + 19), P['V3'], 3); limb(d, (19, top + 19), (22, top + 22), P['S2'], 2)
    a = shade_pass(np.array(im))
    return outline(Image.fromarray(a))

# ---------------------------------------------------------------- ETERNAL NAVE

NAVE = [hx('14161e'), hx('1e212c'), hx('2a2e3a'), hx('3a3f4c'), hx('525866'), hx('767c88'), hx('a3a6ad')]

def pew(d, x, base, w, cols, dust=False):
    c0, c1, c2, c3 = cols
    d.rectangle([x, base - 22, x + 3, base], fill=c1)  # end
    d.ellipse([x - 1, base - 26, x + 4, base - 20], fill=c2)
    d.rectangle([x + 3, base - 20, x + w, base - 17], fill=c2); d.line([x + 3, base - 20, x + w, base - 20], fill=c3)  # back rail
    d.rectangle([x + 3, base - 10, x + w, base - 8], fill=c2); d.line([x + 3, base - 10, x + w, base - 10], fill=c3)  # seat
    d.rectangle([x + w - 3, base - 22, x + w, base], fill=c1)
    if dust:
        d.line([x + 3, base - 21, x + w, base - 21], fill=NAVE[6]); d.line([x + 3, base - 11, x + w, base - 11], fill=NAVE[5])

def nave_far(after):
    far = canvas(W, H, NAVE[1]); d = ImageDraw.Draw(far)
    # one-point perspective down an endless nave
    vx, vy = W // 2, 150
    for y in range(H):
        t = abs(y - vy) / H
        d.line([0, y, W, y], fill=NAVE[1] if y < vy else NAVE[2] if t < 0.25 else NAVE[3])
    # receding arcade: pairs of columns getting closer
    for i in range(14, 0, -1):
        s = 1 / (1 + i * 0.45)
        for side in (-1, 1):
            x = vx + side * (W * 0.62) * s
            cw = max(2, int(40 * s))
            top = vy - 320 * s; bot = vy + 190 * s
            col = NAVE[min(5, 1 + int(5 * s))]
            d.rectangle([x - cw / 2, top, x + cw / 2, bot], fill=col)
        # pointed arch spanning between column pairs (ribs)
        r = W * 0.62 * s
        d.arc([vx - r, vy - 320 * s - r * 0.9, vx + r, vy - 320 * s + r * 0.9], 180, 360, fill=NAVE[min(5, 1 + int(5 * s))], width=max(1, int(4 * s)))
    # pews receding toward the vanishing point (thousands of seats)
    for i in range(40, 0, -1):
        s = 1 / (1 + i * 0.22)
        y = vy + 190 * s
        for side in (-1, 1):
            x0 = vx + side * 14 * s; x1 = vx + side * (W * 0.52) * s
            c = NAVE[min(4, 1 + int(4 * s))]
            d.rectangle([min(x0, x1), y - 12 * s, max(x0, x1), y], fill=c)
            d.line([min(x0, x1), y - 12 * s, max(x0, x1), y - 12 * s], fill=NAVE[min(6, 2 + int(5 * s))])
    # far light at the end of the nave
    far = glow(far, vx, vy - 20, 90, NAVE[6], 0.45)
    if after:
        far = tint(far, hx('6a645a'), 0.12)
    return far

def nave_mid(after):
    mid = canvas(W, H); d = ImageDraw.Draw(mid)
    # colossal compound columns with tall clerestory windows between
    a = np.array(mid)
    for x0 in (-40, 280, 600):
        a[0:H, max(0, x0):min(W, x0 + 80)] = NAVE[3]
    mid = Image.fromarray(a); d = ImageDraw.Draw(mid)
    for x0 in (-40, 280, 600):
        for fx in range(x0 + 6, x0 + 80, 10):
            d.line([fx, 0, fx, H], fill=NAVE[4]); d.line([fx + 1, 0, fx + 1, H], fill=NAVE[2])
        d.rectangle([x0 - 6, 286, x0 + 86, 318], fill=NAVE[4]); d.line([x0 - 6, 286, x0 + 86, 286], fill=NAVE[5])
        if after:
            for k in range(3):
                cx = x0 + 20 + k * 22; y = 60 + k * 70
                d.line([cx, y, cx + 6, y + 14], fill=NAVE[0]); d.line([cx + 6, y + 14, cx + 3, y + 26], fill=NAVE[0])
            d.line([x0 - 6, 285, x0 + 86, 285], fill=NAVE[6])
    # pews in the mid plane, row after row
    for x in range(80, 280, 66): pew(d, x, 316, 58, (NAVE[0], NAVE[1], NAVE[2], NAVE[4]), after)
    for x in range(370, 600, 66): pew(d, x, 316, 58, (NAVE[0], NAVE[1], NAVE[2], NAVE[4]), after)
    return deco.outline_soft(mid)

def nave_fg(after):
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    for x in (0, 110, 470, 580):  # pew backs right in front of the camera
        d.rectangle([x, H - 34, x + 62, H - 26], fill=SIL); d.rectangle([x, H - 40, x + 5, H], fill=SIL); d.rectangle([x + 57, H - 40, x + 62, H], fill=SIL)
        d.ellipse([x - 1, H - 45, x + 6, H - 38], fill=SIL); d.ellipse([x + 56, H - 45, x + 63, H - 38], fill=SIL)
    fg = rim_light(fg, NAVE[4] if not after else NAVE[6], 'top')
    return fg

def nave_props():
    pr = {}
    for after in (False, True):
        im = canvas(64, 28); d = ImageDraw.Draw(im)
        pew(d, 2, 27, 58, (P['M0'], P['M1'], P['M2'], P['M3']), after)
        pr['pew' + ('_after' if after else '')] = outline(im)
    return pr

# ---------------------------------------------------------------- THE EXIT (long hall narrowing to the door) + EPILOGUE

def exit_far():
    far = canvas(W, H, NAVE[0]); d = ImageDraw.Draw(far)
    vx, vy = W // 2, 200
    # converging walls
    for i in range(30, 0, -1):
        s = 1 / (1 + i * 0.3)
        for side in (-1, 1):
            x = vx + side * W * 0.7 * s
            d.rectangle([x - 6 * s, vy - 260 * s, x + 6 * s, vy + 140 * s], fill=NAVE[min(4, 1 + int(4 * s))])
    d.rectangle([0, vy + 4, W, H], fill=NAVE[1])
    for i in range(1, 30):
        y = vy + 140 / (1 + i * 0.3); d.line([0, y, W, y], fill=NAVE[2])
    # tiny warm door far away (crack of light) - a target to walk to
    d.rectangle([vx - 6, vy - 6, vx + 6, vy + 13], fill=P['M1']); d.rectangle([vx - 5, vy + 12, vx + 5, vy + 13], fill=P['O2'])
    far = glow(far, vx, vy + 12, 60, P['O1'], 0.3)
    return far

def exit_mid():
    mid = canvas(W, H); d = ImageDraw.Draw(mid)
    # bare walls with empty niches - everything has been taken away
    for x0 in (20, 180, 420, 580):
        a = np.array(mid); m = lancet_mask(H, W, x0, x0 + 40, 160, 260); a[m] = NAVE[0]
        ring = lancet_mask(H, W, x0 - 3, x0 + 43, 157, 262) & ~m; a[ring] = NAVE[3]; mid = Image.fromarray(a)
    return deco.outline_soft(mid)

def exit_near():
    near = canvas(W, H); d = ImageDraw.Draw(near)
    rng = np.random.default_rng(101)
    # draught: dust and dry leaves streaked toward the door (to the right)
    for _ in range(140):
        x, y = int(rng.integers(0, W)), int(rng.integers(100, 330)); ln = int(rng.integers(2, 6))
        d.line([x, y, x + ln, y - ln // 3], fill=(200, 196, 186, int(rng.integers(60, 150))))
    for _ in range(26):
        x, y = int(rng.integers(0, W)), int(rng.integers(240, 330))
        c = AUTUMN[int(rng.integers(2, 5))]; d.point((x, y), fill=c); d.point((x + 1, y), fill=c)
    return near

def oasis():
    sky = canvas(W, H); a = np.array(sky)
    dawn = [hx('3a5a8a'), hx('6a8ab0'), hx('a8bccc'), hx('f0d6a8'), hx('f6c27a'), hx('fbe7b5')]
    for y in range(H):
        t = min(0.999, y / (H * 0.62)) * 5; i = int(t); f = t - i
        for x in range(W):
            j = i + 1 if (f > 0.66 or (f > 0.33 and (x + y) % 2 == 0)) and i < 5 else i
            a[y, x] = dawn[j]
    sky = Image.fromarray(a); sky = glow(sky, 470, 222, 140, hx('fff4d8'), 0.6)
    d = ImageDraw.Draw(sky); d.ellipse([452, 204, 488, 240], fill=hx('fff8e6'))
    far = canvas(W, H); d = ImageDraw.Draw(far)
    # distant dunes and the water
    d.polygon([(0, 238), (120, 226), (260, 236), (380, 224), (520, 234), (640, 228), (640, 260), (0, 260)], fill=hx('d0a070'))
    d.rectangle([0, 246, W, 270], fill=hx('6aa0b0')); d.line([0, 246, W, 246], fill=hx('cfe6e0'))
    for x in range(10, W, 17): d.line([x, 252 + x % 9, x + 8, 252 + x % 9], fill=hx('a8d0d0'))
    d.line([440, 248, 500, 248], fill=hx('fff4d8'), width=2)
    mid = canvas(W, H); d = ImageDraw.Draw(mid)
    for y in range(268, H):
        d.line([0, y, W, y], fill=hx('6f9a40') if y < 290 else hx('5f8a3a') if y < 320 else hx('4a7030'))
    d.line([0, 268, W, 268], fill=hx('8ab84a'))
    grass(d, 0, W, 272, 3, 12, 5, [hx('4a7030'), hx('7aa848'), hx('9ccc5a')])
    def palm(x, base, h, lean):
        for y in range(h):
            t = y / h; xx = x + lean * t * t
            d.line([xx - 2, base - y, xx + 2, base - y], fill=hx('7a5a3a') if (y // 4) % 2 else hx('5e4428'))
        tx, ty = x + lean, base - h
        for ang in range(0, 360, 40):
            a_ = math.radians(ang)
            pts = [(tx + math.cos(a_) * r, ty + math.sin(a_) * r * 0.5 + (r * r) / 60) for r in range(0, 34, 2)]
            d.line(pts, fill=hx('3e7a3a'), width=3); d.line(pts, fill=hx('6aaa4a'), width=1)
    palm(90, 276, 120, 14); palm(150, 280, 90, -10); palm(590, 274, 110, -18)
    # foundation stones of the little church
    for i, x in enumerate(range(260, 400, 18)):
        h = 8 + (i * 5) % 9
        d.rectangle([x, 278 - h, x + 16, 280], fill=hx('b6a690')); d.line([x, 278 - h, x + 16, 278 - h], fill=hx('e2d6c0'))
    return sky, far, deco.outline_soft(mid)

# ---------------------------------------------------------------- bosses (portrait busts drawn at 2x detail)

def singer_bust():
    im = canvas(32, 48); d = ImageDraw.Draw(im)
    # gaunt old man, burgundy choir robe with faded gold, hood down, grey hair to the shoulders, mouth open, sound lines
    d.polygon([(4, 47), (7, 26), (13, 22), (21, 22), (26, 26), (29, 47)], fill=P['R2'])
    d.polygon([(4, 47), (7, 26), (10, 25), (9, 47)], fill=P['R3'])
    d.line([16, 24, 16, 47], fill=P['Y1']); d.line([13, 24, 13, 47], fill=P['Y0']); d.line([19, 24, 19, 47], fill=P['Y0'])
    for y in range(28, 46, 4): d.point((16, y), fill=P['Y2'])
    d.polygon([(8, 25), (12, 20), (22, 20), (26, 25), (17, 27)], fill=P['R1'])  # hood fallen on shoulders
    d.ellipse([11, 5, 22, 20], fill=P['S2']); d.line([20, 6, 22, 18], fill=P['S1'])
    d.polygon([(10, 6), (16, 2), (22, 5), (14, 7), (12, 20), (9, 22)], fill=P['L'])  # hair
    d.line([10, 8, 9, 22], fill=P['W'])
    d.point((19, 10), fill=P['K']); d.line([18, 9, 20, 9], fill=P['S1'])
    d.ellipse([18, 14, 21, 18], fill=P['K'])  # open mouth, singing
    d.line([15, 12, 16, 16], fill=P['S1'])  # sunken cheek
    for k in range(3):
        d.arc([20 + k * 3, 12 - k * 2, 26 + k * 4, 20 + k * 2], 300, 60, fill=P['O3'] if k == 0 else P['W'])
    a = shade_pass(np.array(im)); return outline(Image.fromarray(a))

def archivist_bust():
    im = canvas(32, 48); d = ImageDraw.Draw(im)
    # tall, long grey mantle stitched from pages, smooth blank pale mask, lines of text across it
    d.polygon([(3, 47), (7, 22), (13, 18), (21, 18), (27, 22), (30, 47)], fill=P['g'])
    for y in range(24, 47, 3):
        for x in range(6, 28, 1):
            if (x * 3 + y) % 7 < 4: d.point((x, y), fill=P['l'])
    for x in range(8, 28, 6): d.line([x, 22, x - 1, 47], fill=P['G'])
    d.polygon([(9, 20), (12, 4), (16, 1), (21, 4), (24, 20)], fill=P['G'])  # hood
    d.ellipse([12, 5, 21, 19], fill=P['W']); d.line([13, 7, 13, 17], fill=P['L'])
    for y in (9, 12, 15): d.line([14, y, 19 - (y % 2), y], fill=P['l'])  # lines of text running over the mask
    for (x, y) in ((2, 10), (27, 6), (29, 30), (1, 34)):
        d.polygon([(x, y), (x + 4, y - 1), (x + 5, y + 3), (x + 1, y + 4)], fill=P['W']); d.line([x + 1, y + 1, x + 4, y + 1], fill=P['l'])
    a = shade_pass(np.array(im)); return outline(Image.fromarray(a))

# ---------------------------------------------------------------- build

def save_bg(out, area, layers):
    os.makedirs(f'{out}/backgrounds/{area}', exist_ok=True)
    for n, im in layers.items(): im.save(f'{out}/backgrounds/{area}/{n}.png')

def save_props(out, area, pr):
    os.makedirs(f'{out}/props/{area}', exist_ok=True)
    for n, im in pr.items(): im.save(f'{out}/props/{area}/{n}.png')

def recolor_tiles(sheet, mapping):
    a = np.array(sheet)
    for src, dst in mapping:
        m = np.all(a[..., :3] == np.array(src[:3]), axis=-1); a[m, :3] = dst[:3]
    return Image.fromarray(a)

def build(out):
    save_bg(out, 'still_gardens', {'far': gardens_far(False), 'mid': gardens_mid(False), 'near': gardens_near(False), 'fg': gardens_fg(False),
                                   'far_after': gardens_far(True), 'mid_after': gardens_mid(True), 'near_after': gardens_near(True), 'fg_after': gardens_fg(True)})
    save_props(out, 'still_gardens', gardens_props())
    save_bg(out, 'eternal_nave', {'far': nave_far(False), 'mid': nave_mid(False), 'fg': nave_fg(False),
                                  'far_after': nave_far(True), 'mid_after': nave_mid(True), 'fg_after': nave_fg(True)})
    save_props(out, 'eternal_nave', nave_props())
    save_bg(out, 'the_exit', {'far': exit_far(), 'mid': exit_mid(), 'near': exit_near()})
    import church
    cp = church.props()
    save_props(out, 'the_exit', {'door_closed': cp['door_closed'], 'door_open': cp['door_open'], 'bench': cp.get('bench_blanket', cp['door_closed'])})
    sky, far, mid = oasis(); save_bg(out, 'epilogue_oasis', {'sky': sky, 'far': far, 'mid': mid})
    # Ivel
    iv = {'idle': ([ivel_frame('snip', k) for k in range(4)], 3, True),
          'idle_after': ([ivel_frame('leaf', breathe=b) for b in (0, 0, 1, 1)], 3, True),
          'talk': ([ivel_frame('rest'), ivel_frame('rest', nod=1)], 4, True),
          'walk': ([ivel_frame('rest', bob=b) for b in (0, 1, 1, 0, 0, 1, 1, 0)], 8, True)}
    os.makedirs(f'{out}/npc/ivel', exist_ok=True)
    write_sheet(iv, 32, 48, [14, 46], f'{out}/npc/ivel/ivel')
    from npc2 import auto_portrait
    os.makedirs(f'{out}/ui', exist_ok=True)
    pi = auto_portrait(ivel_frame('rest'), mask=False)
    pi.save(f'{out}/ui/portrait_ivel.png')
    auto_portrait(singer_bust(), mask=False).save(f'{out}/ui/portrait_singer.png')
    auto_portrait(archivist_bust(), mask=False).save(f'{out}/ui/portrait_archivist.png')

if __name__ == '__main__':
    build(sys.argv[1])
