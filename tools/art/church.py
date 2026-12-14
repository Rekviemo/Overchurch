"""Small church interior (prologue: church_entrance / night / church_morning)."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline, hx
from temple import stone, T
from hero48 import frame as hero_frame
from npc import keeper_frame

WARM = {'p0': hx('241c1c'), 'p1': hx('33282a'), 'p2': hx('463736'), 'p3': hx('5c4945'), 'p4': hx('766055')}

def lancet(d, x0, x1, spring, base, fill):
    w = x1 - x0
    d.rectangle([x0, spring, x1, base], fill=fill)
    d.pieslice([x0, spring - w, x0 + 2 * w, spring + w], 180, 240, fill=fill)
    d.pieslice([x1 - 2 * w, spring - w, x1, spring + w], 300, 360, fill=fill)

def room(W, H, night=False):
    """Back wall of the small church, detailed: ashlar, pilasters, deep lancet windows with leaded glass,
    carved cornice, faded painted frieze, iron sconces, panelled wainscot, timber roof."""
    from masonry import rich_stone
    ramp = [hx('17121a'), hx('2a2227'), hx('3a2f33'), hx('4b3e40'), hx('5e4f4e'), hx('74625c')]
    a = rich_stone(W, H, ramp, seed=71, moss=hx('2f3a2c'))
    im = Image.fromarray(a); d = ImageDraw.Draw(im)
    rng = np.random.default_rng(5)
    # --- timber roof
    d.rectangle([0, 0, W, 46], fill=hx('120e10'))
    for x in range(0, W, 24): d.line([x, 0, x, 40], fill=hx('1c1617'))           # boards
    for x in range(-40, W + 40, 160):
        d.polygon([(x, 44), (x + 80, 2), (x + 86, 2), (x + 166, 44), (x + 156, 44), (x + 83, 10), (x + 10, 44)], fill=PAL['M1'])
        d.line([x + 10, 44, x + 83, 8], fill=PAL['M3']); d.line([x + 83, 10, x + 83, 44], fill=PAL['M1'])
        d.line([x + 83, 10, x + 83, 44], fill=PAL['M0'])
    d.rectangle([0, 40, W, 45], fill=PAL['M2']); d.line([0, 40, W, 40], fill=PAL['M4']); d.line([0, 45, W, 45], fill=PAL['M0'])
    # cobwebs in the corners of the truss
    for cx in (3, 163, 323, 483):
        for k in range(0, 12, 3): d.arc([cx - k, 46 - k, cx + 14 + k, 60 + k], 270, 360, fill=hx('5e5a62'))
    # --- carved cornice with dentils
    d.rectangle([0, 46, W, 58], fill=ramp[3]); d.line([0, 46, W, 46], fill=ramp[5]); d.line([0, 52, W, 52], fill=ramp[2])
    for x in range(0, W, 6):
        d.rectangle([x, 53, x + 3, 57], fill=ramp[4]); d.point((x, 53), fill=ramp[5]); d.line([x + 3, 54, x + 3, 57], fill=ramp[1])
    d.line([0, 58, W, 58], fill=ramp[0])
    # --- faded painted frieze (three-ring motif), flaking
    fy0 = 196
    d.rectangle([0, fy0, W, fy0 + 14], fill=hx('3e2c2c'))
    d.line([0, fy0, W, fy0], fill=hx('6b5540')); d.line([0, fy0 + 14, W, fy0 + 14], fill=hx('6b5540'))
    for x in range(8, W, 24):
        for k, c in enumerate((hx('7a5a3e'), hx('6a3a38'), hx('7a5a3e'))):
            d.ellipse([x + k * 5, fy0 + 4, x + k * 5 + 5, fy0 + 9], outline=c)
        d.line([x + 17, fy0 + 7, x + 22, fy0 + 7], fill=hx('5a3a30'))
    fa = np.array(im)
    flake = (rng.random((15, W)) < 0.18)
    for yy in range(15):
        row = fa[fy0 + yy]; src = a[fy0 + yy]
        row[flake[yy]] = src[flake[yy]]
    im = Image.fromarray(fa); d = ImageDraw.Draw(im)
    # --- pilasters
    for px in (0, 160, 320, 480, 640):
        x0, x1 = px - 11, px + 11
        d.rectangle([x0, 59, x1, 250], fill=ramp[3])
        d.line([x0, 59, x0, 250], fill=ramp[5]); d.line([x0 + 1, 59, x0 + 1, 250], fill=ramp[4]); d.line([x1, 59, x1, 250], fill=ramp[1])
        for fx in (x0 + 6, x0 + 11, x0 + 16):                     # flutes
            d.line([fx, 76, fx, 232], fill=ramp[2]); d.line([fx + 1, 76, fx + 1, 232], fill=ramp[4])
        for y in range(60, 250, 13): d.line([x0 + 2, y, x1 - 1, y], fill=ramp[2])  # drums
        d.rectangle([x0 - 3, 59, x1 + 3, 70], fill=ramp[4]); d.line([x0 - 3, 59, x1 + 3, 59], fill=ramp[5])   # capital
        d.rectangle([x0 - 1, 66, x1 + 1, 70], fill=ramp[3])
        for lx in range(x0 - 1, x1 + 1, 4): d.point((lx, 64), fill=ramp[1]); d.point((lx + 1, 63), fill=ramp[5])
        d.line([x0 - 3, 71, x1 + 3, 71], fill=ramp[0])
        d.rectangle([x0 - 3, 236, x1 + 3, 250], fill=ramp[4]); d.line([x0 - 3, 236, x1 + 3, 236], fill=ramp[5])  # base
        d.line([x0 - 3, 243, x1 + 3, 243], fill=ramp[2])
        # iron sconce with candle
        sy = 168
        d.line([px - 1, sy, px - 1, sy + 10], fill=PAL['K']); d.line([px - 6, sy + 10, px + 5, sy + 10], fill=PAL['K'])
        d.line([px - 6, sy + 10, px - 1, sy + 4], fill=PAL['K']); d.line([px + 5, sy + 10, px - 1, sy + 4], fill=PAL['K'])
        d.rectangle([px - 2, sy + 3, px, sy + 9], fill=PAL['W']); d.point((px - 1, sy + 2), fill=PAL['O2']); d.point((px - 1, sy + 1), fill=PAL['O3'])
    # --- four deep lancet windows
    sky = (PAL['B1'], PAL['B2'], PAL['B3']) if night else (hx('3a3a55'), hx('5a3f52'), hx('a86a4e'))
    for x in (80, 240, 400, 560):
        # voussoirs (radial arch stones)
        lancet(d, x - 22, x + 22, 104, 170, ramp[1])
        lancet(d, x - 20, x + 20, 104, 170, ramp[4])
        for ang in np.linspace(np.pi * 0.06, np.pi * 0.94, 11):
            cx, cy = x, 104
            d.line([cx + np.cos(ang) * 14 * (1 if ang < np.pi / 2 else 1), cy - np.sin(ang) * 30,
                    cx + np.cos(ang) * 22, cy - np.sin(ang) * 44], fill=ramp[2])
        for y in range(108, 170, 9):
            d.line([x - 20, y, x - 15, y], fill=ramp[2]); d.line([x + 15, y, x + 20, y], fill=ramp[2])
        # splayed reveal (embrasure) lit from outside
        lancet(d, x - 15, x + 15, 104, 168, ramp[5])
        lancet(d, x - 12, x + 12, 104, 166, ramp[3])
        # glass with lead lozenges
        gx0, gx1 = x - 9, x + 9
        lancet(d, gx0, gx1, 104, 164, sky[0])
        d.rectangle([gx0, 136, gx1, 164], fill=sky[1]); d.rectangle([gx0, 152, gx1, 164], fill=sky[2])
        ga = np.array(im)
        for yy in range(78, 165):
            for xx in range(gx0, gx1 + 1):
                if tuple(ga[yy, xx]) in (sky[0], sky[1], sky[2]) and ((xx - x + yy) % 6 == 0 or (x - xx + yy) % 6 == 0):
                    ga[yy, xx] = PAL['D']
        im = Image.fromarray(ga); d = ImageDraw.Draw(im)
        d.line([x, 78, x, 164], fill=PAL['D'])
        # sill
        d.rectangle([x - 18, 167, x + 18, 172], fill=ramp[4]); d.line([x - 18, 167, x + 18, 167], fill=ramp[5])
        d.line([x - 18, 172, x + 18, 172], fill=ramp[0])
    # --- small arched niche with a clay lamp between window 2 and 3 (below frieze)
    nx = 320
    # --- panelled wainscot
    d.rectangle([0, 250, W, 288], fill=PAL['M1'])
    d.rectangle([0, 250, W, 254], fill=PAL['M2']); d.line([0, 250, W, 250], fill=PAL['M4']); d.line([0, 254, W, 254], fill=PAL['M0'])
    for x in range(0, W, 40):
        d.rectangle([x + 4, 258, x + 35, 283], fill=PAL['M0'])
        d.rectangle([x + 6, 260, x + 33, 281], fill=PAL['M2'])
        d.line([x + 6, 260, x + 33, 260], fill=PAL['M3']); d.line([x + 6, 260, x + 6, 281], fill=PAL['M3'])
        d.rectangle([x + 10, 264, x + 29, 277], fill=PAL['M1'])
        d.line([x + 1, 254, x + 1, 288], fill=PAL['M0'])
    d.rectangle([0, 285, W, 288], fill=PAL['M0'])
    # --- lighting: darker towards the roof and the corners
    fa = np.array(im).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    k = 0.55 + 0.45 * np.clip((yy - 30) / 200, 0, 1)
    k *= 1 - 0.25 * (np.abs(xx - W / 2) / (W / 2)) ** 2
    k *= (0.6 if night else 0.85)
    fa[..., :3] *= k[..., None]
    return Image.fromarray(np.clip(fa, 0, 255).astype(np.uint8))

def props():
    P = {}
    im = canvas(64, 28); d = ImageDraw.Draw(im)  # table
    d.rectangle([0, 0, 63, 4], fill=PAL['M2']); d.line([0, 0, 63, 0], fill=PAL['M4']); d.line([0, 4, 63, 4], fill=PAL['M0'])
    for x in (4, 56): d.rectangle([x, 5, x + 3, 27], fill=PAL['M1']); d.line([x, 5, x, 27], fill=PAL['M3'])
    d.line([8, 14, 55, 14], fill=PAL['M0'])
    P['table'] = outline(im)
    im = canvas(16, 10); d = ImageDraw.Draw(im)  # bread loaf
    d.ellipse([1, 2, 14, 9], fill=PAL['Y1']); d.ellipse([2, 2, 12, 6], fill=PAL['Y2'])
    for x in (5, 8, 11): d.line([x, 3, x - 1, 5], fill=PAL['Y0'])
    P['bread'] = outline(im)
    im = canvas(18, 10); d = ImageDraw.Draw(im)  # bread wrapped in cloth (morning)
    d.polygon([(1, 9), (3, 2), (9, 0), (15, 2), (17, 9)], fill=PAL['W']); d.line([3, 2, 9, 0], fill=PAL['W'])
    d.line([9, 0, 9, 9], fill=PAL['L']); d.line([1, 9, 17, 9], fill=PAL['L']); d.point((9, 4), fill=PAL['R2'])
    P['bread_wrapped'] = outline(im)
    im = canvas(10, 14); d = ImageDraw.Draw(im)  # clay water jug
    d.ellipse([1, 4, 9, 13], fill=WARM['p4']); d.rectangle([3, 0, 7, 5], fill=WARM['p4']); d.line([3, 0, 7, 0], fill=PAL['S3'])
    d.arc([6, 3, 10, 9], 270, 90, fill=WARM['p3']); d.line([2, 6, 2, 11], fill=PAL['S2'])
    P['jug'] = outline(im)
    im = canvas(80, 22); d = ImageDraw.Draw(im)  # wall bench with folded blanket
    d.rectangle([0, 8, 79, 12], fill=PAL['M2']); d.line([0, 8, 79, 8], fill=PAL['M4'])
    for x in (3, 74): d.rectangle([x, 13, x + 3, 21], fill=PAL['M1'])
    d.rectangle([48, 3, 74, 8], fill=PAL['R1']); d.line([48, 3, 74, 3], fill=PAL['R2']); d.line([48, 6, 74, 6], fill=PAL['R0'])
    P['bench_blanket'] = outline(im)
    im = canvas(6, 20); d = ImageDraw.Draw(im)  # the candle that does not melt
    d.rectangle([1, 6, 4, 19], fill=PAL['W']); d.line([1, 6, 1, 19], fill=PAL['L'] if False else PAL['W']); d.line([4, 7, 4, 19], fill=PAL['L'])
    d.point((2, 5), fill=PAL['D']); d.line([2, 1, 2, 4], fill=PAL['O2']); d.point((2, 0), fill=PAL['O3']); d.point((3, 3), fill=PAL['O1'])
    P['candle_single'] = im
    # entrance door: closed / opening light (for the morning reveal)
    for n, op in (('door_closed', False), ('door_open', True)):
        im = canvas(40, 64); d = ImageDraw.Draw(im)
        d.rectangle([0, 10, 39, 63], fill=PAL['g']); d.ellipse([0, 0, 39, 24], fill=PAL['g'])
        if op:
            d.rectangle([4, 14, 35, 63], fill=PAL['O3']); d.ellipse([4, 4, 35, 26], fill=PAL['O3'])
            d.rectangle([8, 26, 31, 63], fill=PAL['O2'])
            d.polygon([(4, 14), (14, 18), (14, 63), (4, 63)], fill=PAL['M1'])   # door leaf swung inward
        else:
            d.rectangle([4, 14, 35, 63], fill=PAL['M1']); d.ellipse([4, 4, 35, 26], fill=PAL['M1'])
            for x in (11, 19, 27): d.line([x, 8, x, 63], fill=PAL['M0'])
            for y in (24, 48): d.rectangle([5, y, 34, y + 2], fill=PAL['D'])
            d.ellipse([29, 36, 32, 39], fill=PAL['Y2'])
        P[n] = outline(im)
    return P

def tileset():
    tiles = {}
    for i in range(3):
        a = np.zeros((T, T, 4), np.uint8); a[:] = PAL['M1']
        for y in range(0, T, 4):
            a[y, :] = PAL['M0']; a[y + 1, :] = PAL['M2']
            seam = (y * 5 + i * 7) % T; a[y:y + 4, seam] = PAL['M0']
        tiles[f'wood_fill_{i}'] = a.copy()
        a[0, :] = PAL['M4']; a[1, :] = PAL['M3']
        tiles[f'wood_top_{i}'] = a
    return tiles

def build(out):
    W, H = 640, 360
    tiles, P = tileset(), props()
    tdir, pdir, bdir = f'{out}/tiles/church', f'{out}/props/church', f'{out}/backgrounds/church'
    for p in (tdir, pdir, bdir): os.makedirs(p, exist_ok=True)
    names = list(tiles)
    ts = canvas(8 * T, T)
    for i, n in enumerate(names): ts.alpha_composite(Image.fromarray(tiles[n]), (i * T, 0))
    ts.save(f'{tdir}/tileset.png')
    json.dump({'tile_size': T, 'columns': 8, 'tiles': {n: i for i, n in enumerate(names)},
               'collision': {n: True for n in names}, 'one_way': []}, open(f'{tdir}/tileset.json', 'w'), indent=2)
    for n, im in P.items(): im.save(f'{pdir}/{n}.png')
    room(W, H).save(f'{bdir}/room_evening.png'); room(W, H, night=True).save(f'{bdir}/room_night.png')
    # demo: evening supper
    sc = room(W, H).convert('RGBA'); fy = 288
    for x in range(0, W, T):
        for y in range(fy, H, T):
            sc.alpha_composite(Image.fromarray(tiles[f'wood_top_{x // T % 3}' if y == fy else f'wood_fill_{(x + y) // T % 3}']), (x, y))
    a = np.array(sc).astype(np.float32); a[fy:, :, :3] *= 0.6; sc = Image.fromarray(a.astype(np.uint8))
    sc.alpha_composite(P['door_closed'], (20, fy - 64))
    sc.alpha_composite(P['bench_blanket'], (470, fy - 22))
    sc.alpha_composite(P['table'], (300, fy - 28))
    sc.alpha_composite(P['bread'], (318, fy - 38)); sc.alpha_composite(P['jug'], (344, fy - 42))
    sc.alpha_composite(P['candle_single'], (356, fy - 48))
    sc = glow(sc, 358, fy - 47, 150, PAL['O1'], 0.5)
    sc.alpha_composite(hero_frame(), (250, fy - 54))
    k = keeper_frame().transpose(Image.FLIP_LEFT_RIGHT)
    sc.alpha_composite(k, (372, fy - 46))
    return sc

if __name__ == '__main__':
    out = sys.argv[1]
    build(out).save(f'{out}/../church_demo.png')
