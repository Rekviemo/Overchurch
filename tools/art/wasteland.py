"""Wasteland at dusk (prologue): parallax sky/far/mid, ground tileset, props, small church exterior."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline, hx
from temple import stone, T
from hero48 import frame as hero_frame

rng = np.random.default_rng(23)
# dusk ramp: cold blue night above, burgundy-ochre glow at horizon (GDD palette, warm accent low)
SKY = [hx('0f1622'), hx('172233'), hx('23334a'), hx('3a3a55'), hx('5a3f52'), hx('7f4a4c'), hx('a86a4e'), hx('c99a62')]
EARTH = {'e0': hx('1c1614'), 'e1': hx('2b211c'), 'e2': hx('3d2f26'), 'e3': hx('544034'), 'e4': hx('6e5643'), 'e5': hx('8c7256')}

def dither_grad(W, H, cols, y0=0, y1=None):
    y1 = y1 or H
    a = np.zeros((H, W, 4), np.uint8)
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16
    for y in range(H):
        t = np.clip((y - y0) / (y1 - y0), 0, 1) * (len(cols) - 1)
        i = int(t); f = t - i
        for x in range(W):
            j = min(i + (1 if f > bayer[y % 4, x % 4] else 0), len(cols) - 1)
            a[y, x] = cols[j]
    return a

def ridge(W, base, amp, rough, seed):
    r = np.random.default_rng(seed)
    pts = np.cumsum(r.normal(0, rough, W)); pts -= np.linspace(pts[0], pts[-1], W)
    k = np.convolve(pts, np.ones(9) / 9, mode='same')
    return (base - amp * (k - k.min()) / (np.ptp(k) + 1e-6)).astype(int)

def mesa_line(W, base, seed):
    """Flat-topped buttes: plateaus with steep sides."""
    r = np.random.default_rng(seed)
    h = np.full(W, base)
    x = int(r.integers(0, 40))
    while x < W:
        w = int(r.integers(30, 110)); top = base - int(r.integers(12, 45))
        for i in range(w):
            edge = min(i, w - i)
            h[min(W - 1, x + i)] = min(h[min(W - 1, x + i)], top + max(0, 8 - edge) * 2 + int(r.integers(0, 2)))
        x += w + int(r.integers(20, 120))
    return h

def fill_below(a, heights, col, shade=None):
    H = a.shape[0]
    for x, h in enumerate(heights):
        a[max(0, h):, x] = col
        if shade is not None and 0 <= h < H:
            a[h, x] = shade

def church_exterior():
    """Small lone church, ~96x120: plain stone nave, short bell tower, one lit window, door."""
    im = canvas(100, 124); d = ImageDraw.Draw(im)
    wall, wall_l, wall_d = PAL['g'], PAL['l'], PAL['G']
    # nave
    d.rectangle([8, 60, 74, 121], fill=wall)
    d.polygon([(4, 62), (41, 34), (78, 62)], fill=PAL['R1'])           # roof
    d.line([4, 62, 41, 34], fill=PAL['R2']); d.line([41, 34, 78, 62], fill=PAL['R0'])
    for y in range(40, 62, 4): d.line([41 - (y - 34) * 37 // 28 + 2, y, 41 + (y - 34) * 37 // 28 - 2, y], fill=PAL['R0'])
    # tower
    d.rectangle([72, 30, 94, 121], fill=wall_d)
    d.rectangle([72, 30, 74, 121], fill=wall)
    d.polygon([(70, 31), (83, 4), (96, 31)], fill=PAL['R1']); d.line([70, 31, 83, 4], fill=PAL['R2'])
    d.line([83, 0, 83, 4], fill=PAL['Y1']); d.point((83, 0), fill=PAL['Y2'])
    d.rectangle([79, 40, 87, 52], fill=PAL['K']); d.ellipse([79, 36, 87, 46], fill=PAL['K'])  # belfry opening
    d.polygon([(80, 47), (86, 47), (85, 43), (81, 43)], fill=PAL['Y0'])                       # the bell
    # stone courses
    a = np.array(im)
    m = np.all(a[..., :3] == wall[:3], axis=-1)
    st = stone(100, 124, 'g', 'l', 'G', 'G', (12, 6), seed=3)
    a[m] = st[m]
    im = Image.fromarray(a); d = ImageDraw.Draw(im)
    # door
    d.rectangle([33, 92, 49, 121], fill=PAL['M0']); d.ellipse([33, 86, 49, 100], fill=PAL['M0'])
    d.rectangle([35, 94, 47, 121], fill=PAL['M1']); d.ellipse([35, 88, 47, 100], fill=PAL['M1'])
    d.line([41, 90, 41, 121], fill=PAL['M0']); d.point((44, 106), fill=PAL['Y2'])
    d.rectangle([30, 120, 52, 122], fill=PAL['l'])  # step
    # lit window (warm) + small round window
    d.rectangle([14, 72, 24, 88], fill=PAL['O1']); d.ellipse([14, 67, 24, 77], fill=PAL['O1'])
    d.rectangle([16, 74, 22, 88], fill=PAL['O2']); d.line([19, 70, 19, 88], fill=PAL['M0']); d.line([14, 80, 24, 80], fill=PAL['M0'])
    d.rectangle([58, 72, 66, 86], fill=PAL['K']); d.ellipse([58, 68, 66, 76], fill=PAL['K'])
    d.ellipse([36, 66, 46, 76], fill=PAL['K']); d.ellipse([38, 68, 44, 74], fill=PAL['Y0'])
    # cracks, a little weathering
    for (x, y) in ((12, 100), (68, 70), (80, 90)):
        for i in range(6): d.point((x + (i % 2), y + i), fill=PAL['G'])
    # dusk tint: everything but the warm window sinks into evening shadow
    a = np.array(im).astype(np.float32)
    warm = (a[..., 0] > 200) & (a[..., 1] > 120)
    tint = np.array([0.62, 0.56, 0.68])
    a[~warm, :3] *= tint
    im = outline(Image.fromarray(a.astype(np.uint8)))
    return im

def props():
    P = {}
    # dead tree 48x64
    im = canvas(48, 64); d = ImageDraw.Draw(im)
    def branch(x, y, ang, ln, w):
        if ln < 3: return
        x2, y2 = x + np.cos(ang) * ln, y - np.sin(ang) * ln
        d.line([x, y, x2, y2], fill=EARTH['e1'], width=max(1, int(w)))
        branch(x2, y2, ang + rng.uniform(0.25, 0.6), ln * 0.66, w * 0.6)
        branch(x2, y2, ang - rng.uniform(0.25, 0.6), ln * 0.6, w * 0.6)
    branch(24, 63, np.pi / 2 + 0.08, 22, 4)
    P['dead_tree'] = outline(im)
    # rocks
    for n, (w, h) in {'rock_small': (14, 9), 'rock_big': (30, 18)}.items():
        im = canvas(w, h); d = ImageDraw.Draw(im)
        d.polygon([(0, h - 1), (2, h // 2), (w // 3, 1), (w * 2 // 3, 0), (w - 1, h // 2), (w - 1, h - 1)], fill=EARTH['e2'])
        d.line([2, h // 2, w // 3, 1], fill=EARTH['e4']); d.line([w // 3, 1, w * 2 // 3, 0], fill=EARTH['e5'])
        d.polygon([(w * 2 // 3, 2), (w - 2, h // 2), (w - 2, h - 2), (w * 2 // 3, h - 2)], fill=EARTH['e1'])
        P[n] = outline(im)
    # dry grass tufts 16x10
    im = canvas(16, 10); d = ImageDraw.Draw(im)
    for x in range(1, 15, 2):
        hgt = int(rng.integers(3, 9)); lean = int(rng.integers(-2, 3))
        d.line([x, 9, x + lean, 9 - hgt], fill=EARTH['e4'] if x % 4 else PAL['Y1'])
    P['dry_grass'] = im
    # old wooden signpost 20x36 (blank boards: no text baked in)
    im = canvas(20, 36); d = ImageDraw.Draw(im)
    d.rectangle([9, 4, 10, 35], fill=PAL['M1']); d.line([9, 4, 9, 35], fill=PAL['M3'])
    d.polygon([(1, 8), (16, 8), (19, 11), (16, 14), (1, 14)], fill=PAL['M2']); d.line([1, 8, 16, 8], fill=PAL['M4'])
    d.polygon([(18, 18), (3, 18), (0, 21), (3, 24), (18, 24)], fill=PAL['M2']); d.line([3, 18, 18, 18], fill=PAL['M4'])
    P['signpost'] = outline(im)
    from churchext import church_exterior as big_church
    P['church_exterior'] = big_church()
    return P

def tileset():
    tiles = {}
    for i in range(3):
        f = stone(T, T, 'D', 'G', 'K', 'K', (16, 16), seed=40 + i, speck=False)
        a = np.zeros((T, T, 4), np.uint8); a[:] = EARTH['e1']
        r = np.random.default_rng(50 + i)
        for _ in range(26):
            x, y = r.integers(0, T), r.integers(0, T); a[y, x] = EARTH['e0'] if r.random() < .6 else EARTH['e2']
        for _ in range(2):  # pebbles
            x, y = r.integers(1, T - 2), r.integers(5, T - 1); a[y, x:x + 2] = EARTH['e3']; a[y + 1 if y + 1 < T else y, x:x + 2] = EARTH['e0']
        tiles[f'ground_fill_{i}'] = a.copy()
        t = a.copy()
        t[0, :] = EARTH['e5']; t[1, :] = EARTH['e4']; t[2, :] = EARTH['e3']; t[3, :] = EARTH['e2']
        for x in range(0, T, 3 + i):
            t[1:3 + (x % 2), x] = EARTH['e1']  # cracked dry crust
        tiles[f'ground_top_{i}'] = t
    for side in ('left', 'right'):
        t = tiles['ground_top_0'].copy(); c = 0 if side == 'left' else T - 1
        t[:, c] = EARTH['e0']; t[0, c] = EARTH['e3']
        tiles[f'ground_top_{side}'] = t
    # cobbled path near the church
    tiles['path_top'] = stone(T, T, 'g', 'l', 'G', 'D', (8, 4), seed=61)
    return tiles

def backgrounds(W, H):
    sky = Image.fromarray(dither_grad(W, H, SKY, 0, int(H * 0.78)))
    d = ImageDraw.Draw(sky)
    for _ in range(70):  # first stars in the cold part
        x, y = rng.integers(0, W), rng.integers(0, int(H * 0.35))
        d.point((int(x), int(y)), fill=PAL['B5'] if rng.random() < .8 else PAL['W'])
    # low sun just under horizon -> pale disc half-hidden + long thin clouds
    sky = glow(sky, int(W * 0.72), int(H * 0.74), 140, PAL['O1'], 0.35)
    for i in range(7):
        cy = int(H * rng.uniform(0.4, 0.66)); cx = int(rng.uniform(-50, W)); cw = int(rng.uniform(60, 180))
        d = ImageDraw.Draw(sky)
        d.line([cx, cy, cx + cw, cy], fill=SKY[5] if cy > H * .55 else SKY[3]); d.line([cx + 10, cy + 1, cx + cw - 20, cy + 1], fill=SKY[4])
    far = np.zeros((H, W, 4), np.uint8)
    fill_below(far, mesa_line(W, int(H * 0.72), 1), hx('3a2a3a'), hx('5a3f52'))
    fill_below(far, ridge(W, int(H * 0.80), 18, 1.0, 2), hx('2a2030'), hx('3d2c3a'))
    far = Image.fromarray(far)
    mid = np.zeros((H, W, 4), np.uint8)
    fill_below(mid, ridge(W, int(H * 0.86), 26, 1.4, 3), EARTH['e1'], EARTH['e3'])
    mid = Image.fromarray(mid)
    return sky, far, mid

def demo(out):
    W, H = 640, 360
    tiles, P = tileset(), props()
    sky, far, mid = backgrounds(W, H)
    tdir, pdir, bdir = f'{out}/tiles/wasteland', f'{out}/props/wasteland', f'{out}/backgrounds/wasteland'
    for p in (tdir, pdir, bdir): os.makedirs(p, exist_ok=True)
    names = list(tiles); cols = 8
    ts = canvas(cols * T, ((len(names) + cols - 1) // cols) * T)
    for i, n in enumerate(names): ts.alpha_composite(Image.fromarray(tiles[n]), ((i % cols) * T, (i // cols) * T))
    ts.save(f'{tdir}/tileset.png')
    json.dump({'tile_size': T, 'columns': cols, 'tiles': {n: i for i, n in enumerate(names)},
               'collision': {n: True for n in names}, 'one_way': []}, open(f'{tdir}/tileset.json', 'w'), indent=2)
    for n, im in P.items(): im.save(f'{pdir}/{n}.png')
    sky.save(f'{bdir}/sky.png'); far.save(f'{bdir}/far.png'); mid.save(f'{bdir}/mid.png')
    sc = sky.copy(); sc.alpha_composite(far); sc.alpha_composite(mid)
    fy = 304
    # small church on a slight rise in the distance-mid, window glowing
    ch = P['church_exterior']
    sc.alpha_composite(ch, (470, fy - ch.height + 2))
    sc = glow(sc, 489, fy - 44, 40, PAL['O2'], 0.35)
    for x in range(0, W, T):
        for y in range(fy, H, T):
            n = (f'ground_top_{(x * 3 // T) % 3}' if y == fy else f'ground_fill_{(x + y) // T % 3}')
            sc.alpha_composite(Image.fromarray(tiles[n]), (x, y))
    sc.alpha_composite(P['dead_tree'], (60, fy - 64)); sc.alpha_composite(P['rock_big'], (250, fy - 18))
    sc.alpha_composite(P['rock_small'], (120, fy - 9)); sc.alpha_composite(P['signpost'], (390, fy - 36))
    for x in (20, 150, 210, 330, 420, 600): sc.alpha_composite(P['dry_grass'], (x, fy - 10))
    sc.alpha_composite(hero_frame(3, -3), (180, fy - 54))
    return sc

if __name__ == '__main__':
    out = sys.argv[1]
    demo(out).save(f'{out}/../wasteland_demo.png')
