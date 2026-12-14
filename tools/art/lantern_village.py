"""Lantern settlement (Tessa's village 'below the gallery'): homes built into giant arches, warm lanterns."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline, hx
from masonry import rich_stone
from temple import stone, T, tileset as hall_tiles
from scene import lancet_mask
from hero48 import frame as hero_frame
from npc import tessa_frame
from mech import write_sheet

rng = np.random.default_rng(31)
WOOD = [PAL['M0'], PAL['M1'], PAL['M2'], PAL['M3'], PAL['M4']]

def lantern(t, big=False):
    w, h = (12, 20) if big else (8, 14)
    im = canvas(w, h); d = ImageDraw.Draw(im)
    cx = w // 2
    d.line([cx, 0, cx, 2], fill=PAL['g'])
    d.rectangle([1, 3, w - 2, 4], fill=PAL['Y1'])
    d.rectangle([1, h - 4, w - 2, h - 2], fill=PAL['Y1'])
    d.rectangle([2, 5, w - 3, h - 5], fill=[PAL['O2'], PAL['O3'], PAL['O2'], PAL['O1']][t])
    d.line([cx, 5, cx, h - 5], fill=PAL['Y0'])
    d.point((cx, h - 1), fill=PAL['Y0'])
    return outline(im)

def chimes(t):
    """String of small bells across a passage ('don't touch the bells')."""
    im = canvas(32, 18); d = ImageDraw.Draw(im)
    d.line([0, 1, 31, 1], fill=PAL['g'])
    for i, x in enumerate(range(3, 31, 6)):
        sw = [0, 1, 0, -1][(t + i) % 4]
        d.line([x, 1, x + sw, 7 + i % 2 * 3], fill=PAL['l'])
        bx, by = x + sw, 8 + i % 2 * 3
        d.polygon([(bx - 2, by + 4), (bx - 1, by), (bx + 1, by), (bx + 2, by + 4)], fill=PAL['Y2'])
        d.point((bx, by + 5), fill=PAL['Y0'])
    return im

def house():
    """Dwelling built into an arch bay: plastered front, wooden balcony, door, lit window, laundry."""
    im = canvas(96, 112); d = ImageDraw.Draw(im)
    plaster = [hx('2b2329'), hx('3b3034'), hx('4b3e40'), hx('5e4f4e'), hx('74625c'), hx('8a7768')]
    a = rich_stone(96, 112, plaster, seed=9, course=(6, 9), block=(8, 18))
    m = lancet_mask(112, 96, 4, 92, 50, 111)
    a[~m] = 0
    im = Image.fromarray(a); d = ImageDraw.Draw(im)
    # timber frame
    for x in (10, 48, 86): d.rectangle([x, 44, x + 2, 111], fill=WOOD[1])
    d.rectangle([6, 60, 90, 62], fill=WOOD[2]); d.line([6, 60, 90, 60], fill=WOOD[4])
    # balcony
    d.rectangle([2, 58, 94, 60], fill=WOOD[2])
    for x in range(4, 94, 5): d.line([x, 50, x, 58], fill=WOOD[1])
    d.line([2, 50, 94, 50], fill=WOOD[3])
    # door + windows
    d.rectangle([56, 80, 74, 111], fill=WOOD[0]); d.ellipse([56, 74, 74, 88], fill=WOOD[0])
    d.rectangle([58, 82, 72, 111], fill=WOOD[1]); d.line([65, 78, 65, 111], fill=WOOD[0]); d.point((70, 96), fill=PAL['Y2'])
    d.rectangle([20, 76, 38, 92], fill=PAL['D']); d.rectangle([22, 78, 36, 90], fill=PAL['O2'])
    d.line([29, 78, 29, 90], fill=WOOD[1]); d.line([22, 84, 36, 84], fill=WOOD[1])
    d.rectangle([40, 24, 52, 40], fill=PAL['D']); d.rectangle([42, 26, 50, 38], fill=PAL['O1'])
    d.rectangle([19, 93, 39, 95], fill=WOOD[2])
    for x, c in ((22, 'O1'), (27, 'R2'), (33, 'B4')): d.rectangle([x, 90, x + 3, 93], fill=PAL[c])  # pots on the sill
    # laundry line on the balcony
    d.line([8, 66, 46, 68], fill=PAL['l'])
    for x, c, hh in ((12, 'W', 8), (20, 'R2', 10), (30, 'B4', 7), (38, 'L', 9)):
        d.rectangle([x, 67, x + 5, 67 + hh], fill=PAL[c]); d.line([x + 5, 67, x + 5, 67 + hh], fill=PAL['D'])
    return outline(im)

def workbench():
    im = canvas(48, 30); d = ImageDraw.Draw(im)
    d.rectangle([0, 12, 47, 15], fill=WOOD[2]); d.line([0, 12, 47, 12], fill=WOOD[4])
    for x in (2, 43): d.rectangle([x, 16, x + 2, 29], fill=WOOD[1])
    d.rectangle([2, 22, 45, 23], fill=WOOD[1])
    for x in (6, 18): d.rectangle([x, 4, x + 6, 11], fill=PAL['Y1']); d.rectangle([x + 1, 5, x + 5, 10], fill=PAL['D'])  # broken lanterns
    d.line([30, 11, 38, 9], fill=PAL['l']); d.line([38, 9, 40, 11], fill=PAL['L'])   # tool
    d.rectangle([28, 24, 40, 29], fill=WOOD[1]); d.line([28, 24, 40, 24], fill=WOOD[3])  # crate below
    return outline(im)

def crate():
    im = canvas(16, 14); d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 13], fill=WOOD[2]); d.rectangle([0, 0, 15, 13], outline=WOOD[1])
    d.line([0, 0, 15, 13], fill=WOOD[1]); d.line([0, 0, 15, 0], fill=WOOD[4])
    return outline(im)

def barrel():
    im = canvas(14, 18); d = ImageDraw.Draw(im)
    d.ellipse([0, 0, 13, 17], fill=WOOD[2]); d.rectangle([1, 2, 12, 15], fill=WOOD[2])
    for y in (4, 13): d.line([1, y, 12, y], fill=PAL['G'])
    d.line([3, 2, 3, 15], fill=WOOD[3]); d.line([10, 2, 10, 15], fill=WOOD[1])
    return outline(im)

def tiles():
    t = {}
    for i in range(3):  # wooden walkway (one-way) and boardwalk floor
        a = np.zeros((T, T, 4), np.uint8); a[0:5] = WOOD[2]; a[0] = WOOD[4]; a[4] = WOOD[0]
        a[1:4, (5 + i * 5) % 16] = WOOD[0]
        for x in (3, 12): a[5:12, x:x + 2] = WOOD[1]; a[5:12, x] = WOOD[2]
        a[8, 3:14] = WOOD[1]
        t[f'walkway_{i}'] = a
    hall = hall_tiles()
    for k in ('floor_top_0', 'floor_top_1', 'floor_fill_0', 'floor_fill_1'):
        t[k] = hall[k]
    return t

def backgrounds(W, H):
    far = np.zeros((H, W, 4), np.uint8)
    yy = np.arange(H)[:, None]
    cols = [hx('0f1622'), hx('172233'), hx('1f2a3c'), hx('2b2f3f'), hx('3b3442')]
    for y in range(H):
        far[y, :] = cols[min(len(cols) - 1, y * len(cols) // H)]
    far = Image.fromarray(far); d = ImageDraw.Draw(far)
    # distant tiers of dwellings stacked in arches, hundreds of tiny lights
    for tier, (y0, hgt, col) in enumerate(((60, 70, hx('23334a')), (130, 80, hx('2b3a50')), (210, 90, hx('31405a')))):
        a = np.array(far)
        m = np.zeros((H, W), bool); m[y0:y0 + hgt, :] = True
        for x in range(-20, W, 44 + tier * 12):
            m &= ~lancet_mask(H, W, x + 6, x + 38 + tier * 12, y0 + 22, y0 + hgt)
        a[m] = col; far = Image.fromarray(a); d = ImageDraw.Draw(far)
        for _ in range(90 + tier * 30):
            x, y = int(rng.uniform(0, W)), int(rng.uniform(y0 + 4, y0 + hgt))
            d.point((x, y), fill=PAL['O2'] if rng.random() < .6 else PAL['O1'])
        for _ in range(8):  # rope bridges between tiers
            x = int(rng.uniform(0, W - 60)); y = y0 + hgt - 2
            for k in range(60): d.point((x + k, y + int(4 * np.sin(k / 60 * np.pi))), fill=col)
    mid = canvas(W, H); d = ImageDraw.Draw(mid)
    # big foreground arch piers framing the street
    for px in (0, 300, 600):
        a = rich_stone(48, H, [PAL['B0'], PAL['B1'], PAL['B1'], PAL['B2'], PAL['B2'], PAL['B3']], seed=px, course=(10, 14), block=(16, 30))
        a[:, 0:2] = PAL['B3']; a[:, -2:] = PAL['B0']
        mid.alpha_composite(Image.fromarray(a), (px - 24, 0))
    for x in (24, 324):
        a = np.array(mid)
        m = np.zeros((H, W), bool); m[0:120, x:x + 276] = True
        m &= ~lancet_mask(H, W, x, x + 276, 120, H)
        tex = rich_stone(W, H, [PAL['B0'], PAL['B1'], PAL['B1'], PAL['B2'], PAL['B2'], PAL['B3']], seed=x + 1, course=(8, 12), block=(14, 26))
        a[m] = tex[m]
        mid = Image.fromarray(a)
    return far, mid

def build(out):
    W, H = 640, 360
    tdir, pdir, bdir = f'{out}/tiles/lantern_village', f'{out}/props/lantern_village', f'{out}/backgrounds/lantern_village'
    for p in (tdir, pdir, bdir): os.makedirs(p, exist_ok=True)
    tl = tiles(); names = list(tl)
    ts = canvas(8 * T, T)
    for i, n in enumerate(names): ts.alpha_composite(Image.fromarray(tl[n]), (i * T, 0))
    ts.save(f'{tdir}/tileset.png')
    json.dump({'tile_size': T, 'columns': 8, 'tiles': {n: i for i, n in enumerate(names)},
               'collision': {n: True for n in names}, 'one_way': [n for n in names if n.startswith('walkway')]},
              open(f'{tdir}/tileset.json', 'w'), indent=2)
    write_sheet({'idle': ([lantern(t) for t in range(4)], 6, True)}, 8, 14, [4, 0], f'{pdir}/lantern_small')
    write_sheet({'idle': ([lantern(t, True) for t in range(4)], 6, True)}, 12, 20, [6, 0], f'{pdir}/lantern_big')
    write_sheet({'idle': ([chimes(t) for t in range(4)], 5, True)}, 32, 18, [16, 0], f'{pdir}/chimes')
    P = {'house': house(), 'workbench': workbench(), 'crate': crate(), 'barrel': barrel()}
    for n, im in P.items(): im.save(f'{pdir}/{n}.png')
    far, mid = backgrounds(W, H)
    far.save(f'{bdir}/far.png'); mid.save(f'{bdir}/mid.png')
    # demo
    sc = far.copy(); sc.alpha_composite(mid)
    fy = 288
    sc.alpha_composite(P['house'], (70, fy - 112)); sc.alpha_composite(P['house'].transpose(Image.FLIP_LEFT_RIGHT), (420, fy - 112))
    for x in range(0, W, T):
        for y in range(fy, H, T):
            sc.alpha_composite(Image.fromarray(tl['floor_top_%d' % (x // T % 2)] if y == fy else tl['floor_fill_%d' % ((x + y) // T % 2)]), (x, y))
    for x in range(200, 330, T): sc.alpha_composite(Image.fromarray(tl[f'walkway_{x // T % 3}']), (x, 200))
    d = ImageDraw.Draw(sc)
    for x0, x1 in ((40, 300), (330, 620)):  # garland ropes with lanterns
        for k in range(x0, x1): d.point((k, 70 + int(18 * np.sin((k - x0) / (x1 - x0) * np.pi))), fill=PAL['D'])
        for k in range(x0 + 20, x1 - 10, 40):
            ly = 70 + int(18 * np.sin((k - x0) / (x1 - x0) * np.pi))
            sc.alpha_composite(lantern(k % 4), (k - 4, ly)); sc = glow(sc, k, ly + 8, 26, PAL['O1'], 0.35)
            d = ImageDraw.Draw(sc)
    sc.alpha_composite(P['workbench'], (230, fy - 30)); sc.alpha_composite(lantern(1, True), (252, fy - 52))
    sc = glow(sc, 258, fy - 42, 50, PAL['O1'], 0.4)
    sc.alpha_composite(Image.open(f'{pdir}/chimes.png').crop((0, 0, 32, 18)), (330, 140))
    sc.alpha_composite(P['crate'], (390, fy - 14)); sc.alpha_composite(P['barrel'], (408, fy - 18)); sc.alpha_composite(P['crate'], (392, fy - 28))
    sc.alpha_composite(tessa_frame(), (284, fy - 46))
    sc.alpha_composite(hero_frame().transpose(Image.FLIP_LEFT_RIGHT), (300, fy - 54))
    return sc

if __name__ == '__main__':
    out = sys.argv[1]
    build(out).save(f'{out}/../lantern_village_demo.png')
