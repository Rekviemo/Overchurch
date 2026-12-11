"""Temple hall (first interior area) for style B: 16px tileset, props, parallax backgrounds, demo scene."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline
from scene import lancet_mask, arcade, paint, vgrad
from hero48 import frame as hero_frame
from masonry import rich_stone

T = 16
rng = np.random.default_rng(11)

def stone(w, h, base, hi, lo, mortar, brick=(16, 8), seed=0, speck=True):
    """Pixel-art masonry: offset courses, lit top-left edges, shaded bottom-right, sparse specks."""
    r = np.random.default_rng(seed)
    a = np.zeros((h, w, 4), np.uint8); a[:] = PAL[base]
    bw, bh = brick
    for row in range(0, h, bh):
        off = (row // bh % 2) * bw // 2
        a[row, :] = PAL[mortar]
        for x in range(-off, w, bw):
            if 0 <= x < w:
                a[row:row + bh, x] = PAL[mortar]
            x0, x1 = max(0, x + 1), min(w, x + bw)
            if x0 < x1:
                a[row + 1, x0:x1 - 1] = PAL[hi]
                if row + bh - 1 < h: a[row + bh - 1, x0:x1] = PAL[lo]
                a[row + 1:min(h, row + bh), max(0, x1 - 1)] = PAL[lo]
                if x + 1 >= 0: a[row + 1:min(h, row + bh - 1), x0] = PAL[hi] if x0 == x + 1 else a[row + 1:min(h, row + bh - 1), x0]
    if speck:
        for _ in range(w * h // 40):
            x, y = r.integers(0, w), r.integers(0, h)
            if tuple(a[y, x]) == PAL[base]:
                a[y, x] = PAL[lo] if r.random() < 0.7 else PAL[hi]
    return a

def crack(a, seed):
    r = np.random.default_rng(seed)
    x, y = r.integers(3, a.shape[1] - 3), r.integers(3, 6)
    for _ in range(r.integers(4, 9)):
        if 0 <= y < a.shape[0] and 0 <= x < a.shape[1]:
            a[y, x] = PAL['D']
        x += r.integers(-1, 2); y += 1
    return a

def tileset():
    tiles = {}
    for i in range(3):
        f = stone(T, T, 'D', 'G', 'K', 'K', (16, 8), seed=i)
        if i == 2: crack(f, 5)
        tiles[f'floor_fill_{i}'] = f
        t = f.copy()
        t[0, :] = PAL['L']; t[1, :] = PAL['l']; t[2:4, :] = PAL['g']; t[4, :] = PAL['G']; t[5, :] = PAL['K']
        if i == 1: t[0, 5:9] = PAL['l']  # worn
        tiles[f'floor_top_{i}'] = t
    for side in ('left', 'right'):
        t = tiles['floor_top_0'].copy()
        col = 0 if side == 'left' else T - 1
        t[:, col] = PAL['D']; t[0:2, col] = PAL['l']
        tiles[f'floor_top_{side}'] = t
    for i in range(3):  # back wall (cold, in shadow) – decorative, no collision
        tiles[f'wall_{i}'] = stone(T, T, 'B2', 'B3', 'B1', 'B0', (16, 8), seed=10 + i)
    # pillar pieces (16 wide), fluted
    sh = np.zeros((T, T, 4), np.uint8)
    for x in range(T):
        c = ['B1', 'B3', 'B3', 'B4', 'B3', 'B2', 'B3', 'B4', 'B3', 'B2', 'B2', 'B3', 'B2', 'B1', 'B1', 'B0'][x]
        sh[:, x] = PAL[c]
    sh[:, 4] = PAL['B1']; sh[:, 8] = PAL['B1']; sh[:, 12] = PAL['B0']
    tiles['pillar_shaft'] = sh
    cap = sh.copy()
    cap[0:3, :] = PAL['B4']; cap[0, :] = PAL['B5']; cap[3, :] = PAL['B1']
    cap[4:7, 1:15] = PAL['B3']; cap[6, 1:15] = PAL['B1']
    for x in range(1, 15, 3): cap[4:6, x] = PAL['B5']
    tiles['pillar_capital'] = cap
    base = sh.copy()
    base[10:16, :] = PAL['B3']; base[10, :] = PAL['B5']; base[13, :] = PAL['B4']; base[15, :] = PAL['B0']
    tiles['pillar_base'] = base
    # thin one-way ledge (wooden gallery plank)
    lg = np.zeros((T, T, 4), np.uint8)
    lg[0:4, :] = PAL['M2']; lg[0, :] = PAL['M4']; lg[3, :] = PAL['M0']
    for x in (3, 11): lg[1:3, x] = PAL['M1']
    lg[4:9, 7:9] = PAL['M1']; lg[4, 2:14] = PAL['M0']
    tiles['ledge_wood'] = lg
    # balustrade segment
    bl = np.zeros((T, T, 4), np.uint8)
    bl[0:3, :] = PAL['g']; bl[0, :] = PAL['L']; bl[2, :] = PAL['D']
    for x in (2, 7, 12):
        bl[3:15, x:x + 3] = PAL['G']; bl[3:15, x] = PAL['l']; bl[7:10, x:x + 3] = PAL['g']; bl[8, x + 1] = PAL['D']
    bl[15, :] = PAL['g']
    tiles['balustrade'] = bl
    return tiles

def props():
    P = {}
    # tall candle stand 16x40
    im = canvas(16, 40); d = ImageDraw.Draw(im)
    d.rectangle([7, 12, 8, 37], fill=PAL['Y1']); d.point((7, 14), fill=PAL['Y2'])
    d.rectangle([4, 36, 11, 38], fill=PAL['Y0']); d.rectangle([5, 35, 10, 35], fill=PAL['Y1'])
    d.rectangle([2, 11, 13, 12], fill=PAL['Y1']); d.line([2, 11, 13, 11], fill=PAL['Y2'])
    for x, hgt in ((3, 6), (7, 8), (11, 5)):
        d.rectangle([x, 11 - hgt, x + 1, 10], fill=PAL['W']); d.point((x + 1, 11 - hgt), fill=PAL['L'])
        d.point((x, 10 - hgt), fill=PAL['O2']); d.point((x, 9 - hgt), fill=PAL['O3'])
        d.point((x + 1, 12), fill=PAL['W'])  # wax drip
    P['candle_stand'] = outline(im)
    # floor candles cluster 16x12
    im = canvas(16, 12); d = ImageDraw.Draw(im)
    for x, hgt in ((2, 4), (5, 7), (9, 3), (12, 5)):
        d.rectangle([x, 11 - hgt, x + 1, 11], fill=PAL['W']); d.point((x, 10 - hgt), fill=PAL['O3'])
    d.line([0, 11, 15, 11], fill=PAL['L'])
    P['candles_floor'] = im
    # pew 48x18
    im = canvas(48, 18); d = ImageDraw.Draw(im)
    d.rectangle([1, 0, 4, 17], fill=PAL['M1']); d.rectangle([43, 0, 46, 17], fill=PAL['M1'])
    d.line([1, 0, 4, 0], fill=PAL['M3']); d.line([43, 0, 46, 0], fill=PAL['M3'])
    d.rectangle([4, 9, 43, 11], fill=PAL['M2']); d.line([4, 9, 43, 9], fill=PAL['M4'])
    d.rectangle([4, 3, 43, 6], fill=PAL['M1']); d.line([4, 3, 43, 3], fill=PAL['M3'])
    d.rectangle([8, 12, 9, 17], fill=PAL['M0']); d.rectangle([38, 12, 39, 17], fill=PAL['M0'])
    d.rectangle([20, 7, 25, 8], fill=PAL['R1'])  # forgotten cloth
    P['pew'] = outline(im)
    # lectern with open book 20x30
    im = canvas(20, 30); d = ImageDraw.Draw(im)
    d.rectangle([8, 9, 11, 27], fill=PAL['M1']); d.line([8, 9, 8, 27], fill=PAL['M3'])
    d.rectangle([4, 27, 15, 29], fill=PAL['M0'])
    d.polygon([(2, 9), (17, 5), (18, 8), (3, 12)], fill=PAL['M2'])
    d.polygon([(3, 7), (10, 5), (10, 8), (4, 10)], fill=PAL['W'])
    d.polygon([(10, 5), (17, 3), (17, 6), (10, 8)], fill=PAL['L'])
    for i in range(3): d.line([5, 8 - i // 2 + 0, 8, 7 - i // 2], fill=PAL['l'])
    d.line([12, 6, 15, 5], fill=PAL['l'])
    d.line([10, 8, 10, 15], fill=PAL['R2'])  # bookmark ribbon
    P['lectern'] = outline(im)
    # faded banner 18x56
    im = canvas(18, 56); d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 17, 2], fill=PAL['Y1']); d.line([0, 0, 17, 0], fill=PAL['Y2'])
    d.polygon([(2, 3), (15, 3), (15, 48), (8, 55), (2, 48)], fill=PAL['R1'])
    d.line([2, 3, 2, 48], fill=PAL['R2']); d.line([3, 3, 3, 47], fill=PAL['R2'])
    d.line([14, 3, 14, 48], fill=PAL['R0']); d.line([15, 3, 15, 48], fill=PAL['R0'])
    # sigil: three stacked rings on a thread (the three seals) – faded gold, no real-world symbol
    d.line([8, 8, 8, 42], fill=PAL['Y0'])
    for cy in (12, 22, 32):
        d.ellipse([5, cy - 3, 11, cy + 3], outline=PAL['Y1']); d.point((8, cy), fill=PAL['Y2'])
    for y in range(40, 48, 3): d.point((rng.integers(4, 13), y), fill=PAL['R0'])  # moth holes
    P['banner'] = outline(im)
    # hanging chandelier 40x48 (chain + ring of candles)
    im = canvas(40, 48); d = ImageDraw.Draw(im)
    for y in range(0, 30, 2): d.point((20, y), fill=PAL['g']); d.point((20, y + 1), fill=PAL['l'])
    d.ellipse([4, 30, 35, 38], outline=PAL['Y1'])
    d.ellipse([5, 31, 34, 37], outline=PAL['Y0'])
    for x in (6, 13, 20, 27, 33):
        d.line([x, 29, x, 33], fill=PAL['W']); d.point((x, 28), fill=PAL['O3']); d.point((x, 27), fill=PAL['O2'])
    d.line([20, 30, 20, 44], fill=PAL['Y1']); d.ellipse([18, 43, 22, 47], fill=PAL['Y1'])
    P['chandelier'] = im
    # book pile 20x14
    im = canvas(20, 14); d = ImageDraw.Draw(im)
    for i, (x, w, c) in enumerate(((1, 17, 'R1'), (3, 14, 'B2'), (2, 15, 'M2'), (5, 11, 'Y0'))):
        y = 11 - i * 3
        d.rectangle([x, y, x + w, y + 2], fill=PAL[c]); d.line([x + 1, y + 1, x + w, y + 1], fill=PAL['W'])
    P['books'] = outline(im)
    return P

def backgrounds(W, H):
    """Parallax layers for the temple hall: far (void + distant city-towers + colossal arcade),
    mid (rose window, light shafts, triforium, big columns)."""
    yy, xx = np.mgrid[0:H, 0:W]
    u = W / 320
    far = np.zeros((H, W, 4), np.uint8)
    from pix import hx as hx_
    yy_ = np.mgrid[0:H, 0:W][0]
    vgrad(far, 0, H, [PAL['B0'], PAL['B1'], PAL['B2'], PAL['B3'], PAL['B2']])
    img = Image.fromarray(far); d = ImageDraw.Draw(img)
    # distant settlements built into the architecture: towers, bridges, warm windows
    for i in range(22):
        tx = int(rng.uniform(-10, W)); tw = int(rng.uniform(5, 14) * u)
        tt = int(H * rng.uniform(0.25, 0.55)); col = PAL['B3'] if i % 3 else PAL['B4']
        d.rectangle([tx, tt, tx + tw, H], fill=col)
        d.polygon([(tx - 2, tt), (tx + tw + 2, tt), (tx + tw // 2, tt - int(tw * 1.8))], fill=col)
        for k in range(int(rng.integers(2, 7))):
            wy = int(rng.uniform(tt + 6, H * 0.7)); wx = tx + int(rng.uniform(2, max(3, tw - 3)))
            d.rectangle([wx, wy, wx + 1, wy + 2], fill=PAL['O2'] if rng.random() < .7 else PAL['O1'])
    for i in range(4):  # thin bridges between towers
        by = int(H * rng.uniform(0.4, 0.6)); bx = int(rng.uniform(0, W * .8))
        d.line([bx, by, bx + int(60 * u), by], fill=PAL['B3'], width=2)
        for k in range(0, int(60 * u), 6): d.point((bx + k, by + 2), fill=PAL['B3'])
    far = np.array(img)
    m = arcade(far, H, W, int(H * 0.80), int(H * 0.52), int(70 * u), PAL['B3'], None, u, offset=int(20 * u))
    tex = rich_stone(W, H, [PAL['B2'], PAL['B3'], PAL['B3'], PAL['B3'], hx_('3d5873'), PAL['B4']], seed=81, course=(9, 14), block=(18, 40), streaks=False)
    far[m] = tex[m]
    # carved archivolts: a lit rim and a shadow rim around every great arch
    inner = (~m) & (yy_ >= int(H * 0.80) - int(H * 0.52) - 6) & (yy_ < int(H * 0.80))
    rim = np.zeros_like(m); rim[1:, :] |= inner[:-1, :] & m[1:, :]; rim[:, 1:] |= inner[:, :-1] & m[:, 1:]; rim[:, :-1] |= inner[:, 1:] & m[:, :-1]
    far[rim] = PAL['B4']
    # fog band
    fog = canvas(W, H); fd = ImageDraw.Draw(fog)
    for i, al in enumerate((18, 26, 34)):
        fd.rectangle([0, int(H * (0.62 + i * 0.05)), W, H], fill=PAL['B4'][:3] + (al,))
    far = Image.fromarray(far); far.alpha_composite(fog)
    # mid layer (transparent where far shows through)
    mid = np.zeros((H, W, 4), np.uint8)
    mid[int(H * 0.2):int(H * 0.2) + int(2 * u), :] = PAL['B4']
    m2 = arcade(mid, H, W, int(H * 0.2), int(H * 0.12), int(14 * u), PAL['B2'], None, u, colw=0.3)
    tex2 = rich_stone(W, H, [PAL['B0'], PAL['B1'], PAL['B2'], PAL['B2'], PAL['B3'], PAL['B4']], seed=82, course=(6, 9), block=(8, 18))
    mid[m2] = tex2[m2]
    # small colonnettes between triforium arches catch the light
    yy2 = np.mgrid[0:H, 0:W][0]
    mid[m2 & (yy2 > int(H * 0.2) - 4) & (yy2 < int(H * 0.2))] = PAL['B3']
    mid[int(H * 0.06):int(H * 0.06) + int(u), :] = PAL['B3']
    vault = rich_stone(W, int(H * 0.06), [PAL['B0'], PAL['B0'], PAL['B1'], PAL['B1'], PAL['B2'], PAL['B2']], seed=83, course=(5, 7), block=(10, 20), streaks=False)
    mid[0:int(H * 0.06), :] = vault
    # carved frieze band under the triforium: repeating three-ring relief
    fb = int(H * 0.2) + int(2 * u)
    mid[fb:fb + 7, :] = PAL['B2']; mid[fb + 7, :] = PAL['B0']
    for x in range(0, W - 18, 18):
        for k in range(3):
            cx = x + 3 + k * 4
            mid[fb + 2:fb + 5, cx] = PAL['B4']; mid[fb + 2:fb + 5, cx + 2] = PAL['B1']; mid[fb + 1, cx + 1] = PAL['B4']; mid[fb + 5, cx + 1] = PAL['B1']
        mid[fb + 3, x + 15:x + 18] = PAL['B3']
    # rose window
    wx0, wx1 = int(W * 0.52), int(W * 0.74); wtop, wbase = int(H * 0.08), int(H * 0.62)
    spring = wtop + int((wx1 - wx0) * 0.9)
    frame_m = lancet_mask(H, W, wx0 - int(5 * u), wx1 + int(5 * u), spring, wbase + int(5 * u))
    glass = lancet_mask(H, W, wx0, wx1, spring, wbase)
    paint(mid, frame_m, PAL['B1'])
    paint(mid, frame_m & ~lancet_mask(H, W, wx0 - int(3 * u), wx1 + int(3 * u), spring, wbase + int(3 * u)), PAL['B3'])
    gcx, gcy = (wx0 + wx1) / 2, wtop + (wx1 - wx0) * 0.75
    r = np.sqrt((xx - gcx) ** 2 + (yy - gcy) ** 2) / u
    ang = (np.arctan2(yy - gcy, xx - gcx) + np.pi) / (2 * np.pi)
    rose = glass & (r < (wx1 - wx0) / u * 0.42)
    ring = (r // 4).astype(int); petal = (ang * 12).astype(int)
    rc = [PAL['O2'], PAL['Y3'], PAL['R3'], PAL['B5'], PAL['R2'], PAL['Y2']]
    ridx = (ring + petal * (ring > 1)) % len(rc)
    for i, c in enumerate(rc): paint(mid, rose & (ridx == i), c)
    paint(mid, rose & ((r % 4) < 0.7), PAL['B1'])
    paint(mid, rose & ((ang * 12) % 1 < 0.06) & (ring > 1), PAL['B1'])
    lower = glass & ~rose; cell = int(5 * u)
    lc = [PAL['B4'], PAL['R2'], PAL['B3'], PAL['Y2'], PAL['B5'], PAL['R3']]
    lidx = ((((xx - wx0) // cell) % 2) * 3 + (yy // (cell * 2)) % 3) % len(lc)
    for i, c in enumerate(lc): paint(mid, lower & (lidx == i), c)
    paint(mid, lower & (yy % (cell * 2) == 0), PAL['B1'])
    paint(mid, glass & (np.abs(xx - (wx0 + wx1) // 2) < 1), PAL['B1'])
    paint(mid, rose & (r < 3), PAL['O3'])
    # columns with masonry + capitals
    for cxp in (0.12, 0.92):
        cx = int(W * cxp); cw = int(22 * u)
        col = rich_stone(cw, H, [PAL['B0'], PAL['B0'], PAL['B1'], PAL['B1'], PAL['B2'], PAL['B3']], seed=int(cxp * 100), course=(10, 14), block=(cw // 2, cw + 1))
        col[:, 0:2] = PAL['B3']; col[:, 2] = PAL['B2']; col[:, -2:] = PAL['B0']
        for fx in range(6, cw - 4, 7):                               # flutes
            col[:, fx] = PAL['B0']; col[:, fx + 1] = PAL['B2']
        for cy, ch in ((int(H * 0.2) - 10, 10), (int(H * 0.06), 8)):  # capitals / bands
            col[cy:cy + ch] = PAL['B3']; col[cy] = PAL['B4']; col[cy + ch - 1] = PAL['B0']
            for lx in range(1, cw, 4): col[cy + 2:cy + ch - 2, lx] = PAL['B2']
        x0 = cx - cw // 2
        mid[:, max(0, x0):x0 + cw] = col[:, max(0, -x0):max(0, -x0) + min(cw, W - max(0, x0))]
    mid = Image.fromarray(mid)
    shafts = canvas(W, H); sd = ImageDraw.Draw(shafts)
    for k, al in ((0, 40), (int(8 * u), 26), (int(16 * u), 18)):
        sd.polygon([(wx0 + k, spring), (wx1 - k, spring), (wx1 - k - int(60 * u), H), (wx0 + k - int(110 * u), H)],
                   fill=PAL['O2'][:3] + (al,))
    return far, mid, shafts

def demo(out):
    W, H = 640, 360
    tiles, P = tileset(), props()
    far, mid, shafts = backgrounds(W, H)
    # export assets
    tdir, pdir, bdir = (f'{out}/tiles/temple_hall', f'{out}/props/temple_hall', f'{out}/backgrounds/temple_hall')
    for p in (tdir, pdir, bdir): os.makedirs(p, exist_ok=True)
    names = list(tiles); cols = 8
    ts = canvas(cols * T, ((len(names) + cols - 1) // cols) * T)
    index = {}
    for i, n in enumerate(names):
        ts.alpha_composite(Image.fromarray(tiles[n]), ((i % cols) * T, (i // cols) * T)); index[n] = i
    ts.save(f'{tdir}/tileset.png')
    json.dump({'tile_size': T, 'columns': cols, 'tiles': index,
               'collision': {n: (n.startswith('floor') or n == 'ledge_wood') for n in names},
               'one_way': ['ledge_wood']}, open(f'{tdir}/tileset.json', 'w'), indent=2)
    for n, im in P.items(): im.save(f'{pdir}/{n}.png')
    far.save(f'{bdir}/far.png'); mid.save(f'{bdir}/mid.png'); shafts.save(f'{bdir}/light_shafts.png')
    # compose demo screen
    sc = far.copy(); sc.alpha_composite(mid); sc.alpha_composite(shafts)
    T_ = lambda n: Image.fromarray(tiles[n])
    fy = 288
    # balcony with balustrade on the right, back-wall stones under it
    for x in range(0, W, T):
        for y in range(fy, H, T):
            sc.alpha_composite(T_(f'floor_top_{(x // T) % 3}' if y == fy else f'floor_fill_{(x * 7 + y) // T % 3}'), (x, y))
    for x in range(256, W, T): sc.alpha_composite(T_('balustrade'), (x, fy - T))
    # upper wooden gallery ledge on the left
    for x in range(96, 176, T): sc.alpha_composite(T_('ledge_wood'), (x, 208))
    sc.alpha_composite(P['books'], (120, 208 - 14))
    sc.alpha_composite(P['banner'], (220, 40)); sc.alpha_composite(P['banner'], (590, 40))
    sc.alpha_composite(P['chandelier'], (300, 0))
    sc.alpha_composite(P['candle_stand'], (88, fy - 40))
    sc.alpha_composite(P['lectern'], (196, fy - 30))
    sc.alpha_composite(P['candles_floor'], (226, fy - 12))
    sc = glow(sc, 95, fy - 34, 60, PAL['O1'], 0.45)
    sc = glow(sc, 320, 30, 50, PAL['O1'], 0.3)
    sc = glow(sc, 233, fy - 8, 30, PAL['O1'], 0.35)
    sc.alpha_composite(hero_frame(), (140, fy - 54))
    a = np.array(sc)
    for i in range(70):  # dust motes in light
        x = int(rng.uniform(W * .25, W * .8)); y = int(rng.uniform(H * .2, fy))
        if a[y, x, 0] > 80: a[y, x] = PAL['O3'] if i % 3 == 0 else PAL['B5']
    sc = Image.fromarray(a)
    return sc, ts, P

if __name__ == '__main__':
    out = sys.argv[1]
    sc, ts, P = demo(out)
    sc.save(f'{out}/../temple_hall_demo.png')
