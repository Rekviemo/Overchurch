"""Lower galleries (dangerous maze, Vedran's lair)."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline, hx
from masonry import rich_stone
from scene import lancet_mask
from temple import T
from mech import write_sheet

rng = np.random.default_rng(73)
DAMP = [hx('0c0f0e'), hx('161c1a'), hx('212a27'), hx('2c3833'), hx('3a4842'), hx('4d5c54')]
MOSS = hx('3a5a3a')
FUNG = [hx('2e6f6a'), hx('4fa59a'), hx('9fe0cf')]

def tiles():
    t = {}
    for i in range(3):
        a = rich_stone(T, T, DAMP, seed=200 + i, course=(6, 9), block=(6, 12), streaks=False, moss=MOSS)
        t[f'floor_fill_{i}'] = a.copy()
        b = a.copy(); b[0] = DAMP[5]; b[1] = DAMP[4]; b[2, ::3] = MOSS
        if i == 2: b[0, 4:9] = 0; b[1, 5:8] = 0  # chipped edge
        t[f'floor_top_{i}'] = b
    # crumbling one-way ledge
    a = np.zeros((T, T, 4), np.uint8); a[0:5] = DAMP[3]; a[0] = DAMP[5]; a[4] = DAMP[1]
    for x in (2, 7, 12): a[5:5 + (x % 4) + 2, x:x + 2] = DAMP[2]
    t['ledge_broken'] = a
    return t

def fungus(t):
    im = canvas(16, 12); d = ImageDraw.Draw(im)
    for i, (x, h) in enumerate(((2, 6), (6, 9), (10, 5), (13, 7))):
        d.line([x, 11, x, 11 - h], fill=FUNG[0]); d.ellipse([x - 2, 10 - h - 1, x + 2, 10 - h + 2], fill=FUNG[1])
        if (i + t) % 3 == 0: d.point((x, 10 - h), fill=FUNG[2])
    return im

def rubble():
    im = canvas(40, 16); d = ImageDraw.Draw(im)
    for _ in range(9):
        x, y, r = rng.integers(2, 36), rng.integers(6, 14), rng.integers(3, 7)
        d.polygon([(x - r, y + 2), (x - r // 2, y - r // 2 - 1), (x + r // 2, y - r // 2), (x + r, y + 2)], fill=DAMP[3])
        d.line([x - r // 2, y - r // 2 - 1, x + r // 2, y - r // 2], fill=DAMP[5])
    d.line([0, 15, 39, 15], fill=DAMP[2])
    return outline(im)

def broken_statue():
    im = canvas(28, 52); d = ImageDraw.Draw(im)
    d.rectangle([4, 44, 23, 51], fill=DAMP[3]); d.line([4, 44, 23, 44], fill=DAMP[5])
    d.polygon([(7, 44), (8, 18), (12, 10), (18, 10), (20, 18), (21, 44)], fill=DAMP[4])
    d.line([8, 18, 7, 44], fill=DAMP[5]); d.line([20, 18, 21, 44], fill=DAMP[2])
    d.polygon([(12, 10), (18, 10), (16, 6), (13, 7)], fill=DAMP[3])  # broken neck: head missing
    for y in range(22, 44, 5): d.line([10, y, 18, y + 2], fill=DAMP[2])
    d.ellipse([20, 46, 27, 51], fill=DAMP[4])  # fallen head
    d.point((23, 48), fill=DAMP[1])
    return outline(im)

def cage():
    im = canvas(20, 40); d = ImageDraw.Draw(im)
    d.line([10, 0, 10, 10], fill=PAL['g'])
    d.ellipse([2, 8, 18, 16], outline=PAL['g']); d.rectangle([2, 12, 18, 36], outline=PAL['g'])
    for x in (6, 10, 14): d.line([x, 12, x, 36], fill=PAL['G'])
    d.line([2, 36, 18, 36], fill=PAL['l'])
    d.rectangle([7, 30, 13, 35], fill=PAL['W']); d.line([7, 32, 13, 32], fill=PAL['l'])  # an old book left inside
    return outline(im)

def vedran_camp():
    """Lair: bedroll, crate desk with notes and candle, wall of pinned pages and a drawn diagram of three rings."""
    P = {}
    im = canvas(64, 48); d = ImageDraw.Draw(im)  # pinned notes board (on the wall)
    d.rectangle([0, 0, 63, 47], fill=PAL['M1']); d.rectangle([0, 0, 63, 47], outline=PAL['M0'])
    for _ in range(10):
        x, y = rng.integers(2, 50), rng.integers(2, 36); w, h = rng.integers(8, 13), rng.integers(9, 12)
        d.rectangle([x, y, x + w, y + h], fill=PAL['W'] if rng.random() < .6 else PAL['L'])
        for k in range(2, h - 1, 2): d.line([x + 2, y + k, x + w - 2, y + k], fill=PAL['l'])
        d.point((x + w // 2, y), fill=PAL['R2'])
    for k, cx in enumerate((22, 32, 42)):  # three rings drawn in charcoal, crossed out
        d.ellipse([cx - 5, 18, cx + 5, 28], outline=PAL['K'])
    d.line([14, 30, 50, 16], fill=PAL['R2'])
    d.line([17, 23, 27, 23], fill=PAL['K']); d.line([37, 23, 47, 23], fill=PAL['K'])
    P['notes_board'] = outline(im)
    im = canvas(40, 22); d = ImageDraw.Draw(im)  # crate desk
    d.rectangle([2, 8, 37, 21], fill=PAL['M2']); d.rectangle([2, 8, 37, 21], outline=PAL['M0']); d.line([2, 8, 37, 21], fill=PAL['M1'])
    d.line([2, 8, 37, 8], fill=PAL['M4'])
    d.polygon([(6, 7), (18, 5), (19, 8), (7, 9)], fill=PAL['W']); d.line([8, 7, 16, 6], fill=PAL['l'])
    d.rectangle([26, 2, 28, 7], fill=PAL['W']); d.point((27, 1), fill=PAL['O3']); d.point((27, 0), fill=PAL['O2'])
    d.rectangle([31, 4, 35, 7], fill=PAL['V2'] if 'V2' in PAL else PAL['G'])
    P['camp_desk'] = outline(im)
    im = canvas(40, 10); d = ImageDraw.Draw(im)  # bedroll
    d.rounded_rectangle([0, 2, 39, 9], 3, fill=hx('3b463c')); d.line([2, 3, 37, 3], fill=hx('55604f'))
    d.ellipse([30, 0, 39, 8], fill=hx('29322c'))
    P['bedroll'] = outline(im)
    return P

def backgrounds(W, H):
    yy, xx = np.mgrid[0:H, 0:W]
    far = rich_stone(W, H, DAMP, seed=81, course=(8, 12), block=(12, 28), moss=MOSS)
    f = far.astype(np.float32); f[..., :3] *= 0.55; far = f.astype(np.uint8)
    # collapsed arcade far away, black voids of side passages
    for x in range(-30, W, 130):
        m = lancet_mask(H, W, x + 20, x + 100, 150, 300)
        far[m] = hx('07090a')
        m2 = lancet_mask(H, W, x + 30, x + 90, 170, 300) & ~m
        far[lancet_mask(H, W, x + 16, x + 104, 146, 300) & ~m] = DAMP[3]
    far = Image.fromarray(far)
    # faint fungus glow spots
    for _ in range(18):
        x, y = int(rng.uniform(0, W)), int(rng.uniform(H * 0.3, H * 0.85))
        far = glow(far, x, y, int(rng.uniform(10, 22)), FUNG[1], 0.25)
    mid = canvas(W, H); d = ImageDraw.Draw(mid)
    # broken pillars and fallen beams in the foreground plane, roots from cracks
    for px, top in ((40, 60), (300, 0), (560, 110)):
        a = rich_stone(40, H - top, DAMP, seed=px + 3, course=(10, 14), block=(18, 40), moss=MOSS)
        a[:, 0:2] = DAMP[5]; a[:, -2:] = DAMP[0]
        if top:  # jagged broken top
            for x in range(40): a[0:int(rng.integers(0, 10)), x] = 0
        mid.alpha_composite(Image.fromarray(a), (px - 20, top))
    d.line([120, 40, 260, 90], fill=PAL['M1'], width=6); d.line([120, 38, 260, 88], fill=PAL['M3'])
    for _ in range(12):
        x = int(rng.uniform(0, W)); y = 0; xx_ = x
        for k in range(int(rng.uniform(20, 70))):
            d.point((xx_, y), fill=hx('2a2219')); y += 1; xx_ += int(rng.integers(-1, 2))
    return far, mid

def build(out):
    W, H = 640, 360
    for k in ('tiles', 'props', 'backgrounds'): os.makedirs(f'{out}/{k}/lower_galleries', exist_ok=True)
    tl = tiles(); names = list(tl)
    ts = canvas(8 * T, T)
    for i, n in enumerate(names): ts.alpha_composite(Image.fromarray(tl[n]), (i * T, 0))
    ts.save(f'{out}/tiles/lower_galleries/tileset.png')
    json.dump({'tile_size': T, 'columns': 8, 'tiles': {n: i for i, n in enumerate(names)},
               'collision': {n: True for n in names}, 'one_way': ['ledge_broken']},
              open(f'{out}/tiles/lower_galleries/tileset.json', 'w'), indent=2)
    pd = f'{out}/props/lower_galleries'
    P = {'rubble': rubble(), 'broken_statue': broken_statue(), 'cage': cage(), **vedran_camp()}
    for n, im in P.items(): im.save(f'{pd}/{n}.png')
    write_sheet({'idle': ([fungus(t) for t in range(3)], 3, True)}, 16, 12, [8, 11], f'{pd}/glow_fungus')
    far, mid = backgrounds(W, H)
    far.save(f'{out}/backgrounds/lower_galleries/far.png'); mid.save(f'{out}/backgrounds/lower_galleries/mid.png')
    sc = far.copy(); sc.alpha_composite(mid)
    fy = 288
    for x in range(0, W, T):
        for y in range(fy, H, T): sc.alpha_composite(Image.fromarray(tl['floor_top_%d' % (x // T % 3)] if y == fy else tl['floor_fill_%d' % ((x + y) // T % 3)]), (x, y))
    for x in range(380, 470, T): sc.alpha_composite(Image.fromarray(tl['ledge_broken']), (x, 210))
    sc.alpha_composite(P['notes_board'], (440, 190 - 0)) if False else None
    sc.alpha_composite(P['notes_board'], (470, 214)); sc.alpha_composite(P['camp_desk'], (500, fy - 22)); sc.alpha_composite(P['bedroll'], (560, fy - 10))
    sc = glow(sc, 527, fy - 20, 60, PAL['O1'], 0.45)
    sc.alpha_composite(P['rubble'], (90, fy - 16)); sc.alpha_composite(P['broken_statue'], (200, fy - 52)); sc.alpha_composite(P['cage'], (340, 40))
    for x in (20, 150, 260): sc.alpha_composite(fungus(x % 3), (x, fy - 12))
    from npc2 import make, VEDRAN
    sc.alpha_composite(make('vedran', VEDRAN).transpose(Image.FLIP_LEFT_RIGHT), (530, fy - 46))
    from hero48 import frame as hf
    sc.alpha_composite(hf(), (380, fy - 54))
    from mech import acolyte
    sc.alpha_composite(acolyte(), (120, fy - 38))
    return sc

if __name__ == '__main__':
    out = sys.argv[1]
    build(out).save(f'{out}/../lower_galleries_demo.png')
