"""Small church interior (prologue: church_entrance / night / church_morning)."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline, hx
from temple import stone, T
from hero48 import frame as hero_frame
from npc import keeper_frame

WARM = {'p0': hx('241c1c'), 'p1': hx('33282a'), 'p2': hx('463736'), 'p3': hx('5c4945'), 'p4': hx('766055')}

def room(W, H, night=False):
    """Back wall: warm-shadowed plaster over stone, wooden beams, narrow windows (dusk or night outside)."""
    a = stone(W, H, 'G', 'g', 'D', 'D', (24, 12), seed=71)
    a = a.astype(np.float32); a[..., :3] *= np.array([1.05, 0.92, 0.88]); a = np.clip(a, 0, 255).astype(np.uint8)
    im = Image.fromarray(a); d = ImageDraw.Draw(im)
    # ceiling beams + roof truss
    d.rectangle([0, 0, W, 40], fill=PAL['M0'])
    for x in range(-20, W, 120):
        d.polygon([(x, 40), (x + 60, 4), (x + 66, 4), (x + 126, 40), (x + 116, 40), (x + 63, 12), (x + 10, 40)], fill=PAL['M1'])
    d.rectangle([0, 40, W, 47], fill=PAL['M2']); d.line([0, 40, W, 40], fill=PAL['M4']); d.line([0, 47, W, 47], fill=PAL['M0'])
    # four narrow windows (one more than the outside has – GDD night oddity, can be removed)
    sky = (PAL['B1'], PAL['B2']) if night else (hx('5a3f52'), hx('a86a4e'))
    for i, x in enumerate((90, 230, 410, 550)):
        d.rectangle([x - 10, 92, x + 10, 160], fill=PAL['D']); d.ellipse([x - 10, 80, x + 10, 104], fill=PAL['D'])
        d.rectangle([x - 7, 94, x + 7, 158], fill=sky[0]); d.ellipse([x - 7, 84, x + 7, 102], fill=sky[0])
        d.rectangle([x - 7, 130, x + 7, 158], fill=sky[1])
        d.line([x, 84, x, 158], fill=PAL['D']); d.line([x - 7, 120, x + 7, 120], fill=PAL['D'])
        d.rectangle([x - 12, 160, x + 12, 163], fill=PAL['g']); d.line([x - 12, 160, x + 12, 160], fill=PAL['l'])
    # wainscot
    d.rectangle([0, 250, W, 288], fill=PAL['M1'])
    for x in range(0, W, 32): d.line([x, 252, x, 288], fill=PAL['M0'])
    d.line([0, 250, W, 250], fill=PAL['M3'])
    a = np.array(im).astype(np.float32)
    a[..., :3] *= (0.55 if night else 0.72)
    return Image.fromarray(a.astype(np.uint8))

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
