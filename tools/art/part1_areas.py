"""Part I areas: church_court (Подворье) and cistern_halls (Цистерны)."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline, hx
from masonry import rich_stone
from scene import lancet_mask
from temple import T, tileset as hall_tiles
from mech import write_sheet

rng = np.random.default_rng(44)
BLUE = [PAL['B0'], PAL['B1'], PAL['B1'], PAL['B2'], PAL['B2'], PAL['B3']]
STONE = [PAL['K'], PAL['D'], PAL['G'], PAL['g'], PAL['l'], PAL['L']]

def paste_mask(a, m, tex): a[m] = tex[m]

# ======================= CHURCH COURT
def court_backgrounds(W, H):
    yy, xx = np.mgrid[0:H, 0:W]
    far = np.zeros((H, W, 4), np.uint8)
    for y in range(H): far[y] = [PAL['B0'], PAL['B1'], PAL['B1'], PAL['B2']][min(3, y * 4 // H)]
    # vault ribs converging overhead
    img = Image.fromarray(far); d = ImageDraw.Draw(img)
    for x in range(-200, W + 200, 80):
        d.line([x, H * 0.55, W / 2 + (x - W / 2) * 0.25, 0], fill=PAL['B2'], width=3)
        d.line([x, H * 0.55, W / 2 + (x - W / 2) * 0.25, 0], fill=PAL['B3'], width=1)
    far = np.array(img)
    # organ-pipe screen / choir loft far behind
    for i, x in enumerate(range(40, W - 40, 9)):
        top = int(H * 0.18 + 30 * abs(np.sin(i * 0.35)))
        far[top:int(H * 0.55), x:x + 6] = PAL['B3']; far[top:int(H * 0.55), x] = PAL['B4']
        far[top + 6:top + 9, x + 1:x + 5] = PAL['B1']
    far[int(H * 0.55):int(H * 0.58)] = PAL['B4']
    m = (yy > H * 0.58)
    paste_mask(far, m, rich_stone(W, H, BLUE, seed=91, course=(8, 12), block=(14, 30)))
    far = Image.fromarray(far)
    # mid: the Court's gatehouse facade, flanked by buttresses with niches of faceless statues
    mid = np.zeros((H, W, 4), np.uint8)
    fac = np.zeros((H, W), bool)
    fac[int(H * 0.22):, 180:460] = True
    fac |= lancet_mask(H, W, 180, 460, int(H * 0.22) + 40, H) & (yy < int(H * 0.22) + 40)
    gate = lancet_mask(H, W, 260, 380, 190, 290)
    DARK = [PAL['K'], PAL['D'], PAL['G'], PAL['G'], PAL['g'], PAL['l']]
    paste_mask(mid, fac & ~gate, rich_stone(W, H, DARK, seed=92, course=(7, 10), block=(12, 24)))
    for bx in (140, 460):
        b = (xx >= bx) & (xx < bx + 40) & (yy > 40)
        paste_mask(mid, b, rich_stone(W, H, DARK, seed=bx, course=(9, 13), block=(18, 30)))
        mid[40:, bx:bx + 2] = PAL['l']; mid[40:, bx + 38:bx + 40] = PAL['K']
        nm = lancet_mask(H, W, bx + 8, bx + 32, 130, 196)
        mid[nm] = PAL['K']
    mid = Image.fromarray(mid); d = ImageDraw.Draw(mid)
    for bx in (140, 460):  # faceless robed statues in the niches
        cx = bx + 20
        d.polygon([(cx - 8, 196), (cx - 6, 150), (cx, 136), (cx + 6, 150), (cx + 8, 196)], fill=PAL['l'])
        d.line([cx - 6, 150, cx - 8, 196], fill=PAL['L']); d.line([cx + 6, 150, cx + 8, 196], fill=PAL['g'])
        d.ellipse([cx - 4, 138, cx + 4, 148], fill=PAL['D'])
        d.rectangle([cx - 10, 196, cx + 10, 200], fill=PAL['g'])
    # rose over the gate, carved archivolts
    d.ellipse([290, 96, 350, 156], fill=PAL['K']); d.ellipse([294, 100, 346, 152], fill=PAL['B2'])
    for k in range(12):
        a_ = k * np.pi / 6
        d.line([320, 126, 320 + 26 * np.cos(a_), 126 + 26 * np.sin(a_)], fill=PAL['K'])
    d.ellipse([312, 118, 328, 134], fill=PAL['Y1'])
    ma = np.array(mid)
    for r_ in (4, 8):
        ring = lancet_mask(H, W, 260 - r_, 380 + r_, 190, 290) & ~lancet_mask(H, W, 260 - r_ + 2, 380 + r_ - 2, 190, 290)
        ma[ring] = PAL['L'] if r_ == 4 else PAL['D']
    # cold top-down falloff so the facade sits in the gloom of the hall
    f = ma.astype(np.float32); k = (0.55 + 0.45 * np.clip(yy / (H * 0.8), 0, 1))[..., None]
    f[..., :3] *= k * np.array([0.85, 0.9, 1.05]); ma = np.clip(f, 0, 255).astype(np.uint8)
    mid = Image.fromarray(ma)
    return far, mid

def court_props():
    P = {}
    # great closed gates 120x100 (fits the gatehouse arch)
    im = canvas(120, 100); d = ImageDraw.Draw(im)
    a = np.array(im); m = lancet_mask(100, 120, 0, 119, 30, 99); a[m] = PAL['M1']; im = Image.fromarray(a); d = ImageDraw.Draw(im)
    d.line([60, 0, 60, 99], fill=PAL['M0'], width=2)
    for x in range(8, 120, 12): d.line([x, 0, x, 99], fill=PAL['M0'])
    for y in (36, 66, 92):
        d.rectangle([0, y, 119, y + 3], fill=PAL['G']); d.line([0, y, 119, y], fill=PAL['l'])
        for x in range(4, 120, 8): d.point((x, y + 1), fill=PAL['L'])
    for cx in (52, 68): d.ellipse([cx - 4, 54, cx + 4, 62], outline=PAL['Y1'], width=2)
    a = np.array(im); a[~m] = 0
    P['court_gates'] = outline(Image.fromarray(a))
    # book of arrivals on a high stand 28x40
    im = canvas(28, 40); d = ImageDraw.Draw(im)
    d.rectangle([12, 14, 15, 37], fill=PAL['M1']); d.line([12, 14, 12, 37], fill=PAL['M3']); d.rectangle([6, 36, 21, 39], fill=PAL['M0'])
    d.polygon([(1, 13), (26, 9), (27, 13), (2, 17)], fill=PAL['M2'])
    d.polygon([(2, 10), (13, 6), (14, 11), (3, 14)], fill=PAL['W']); d.polygon([(14, 6), (26, 4), (26, 9), (14, 11)], fill=PAL['L'])
    for k in range(4): d.line([4, 11 - k // 2 + 0, 12, 8 - k // 2 + k], fill=PAL['l'])
    d.line([14, 11, 14, 20], fill=PAL['R2'])
    d.rectangle([18, 1, 19, 6], fill=PAL['W']); d.point((18, 0), fill=PAL['O3'])  # candle on the stand
    P['book_of_arrivals'] = outline(im)
    # wall of names: slab with carved rows (no readable text) 64x48
    im = canvas(64, 48); d = ImageDraw.Draw(im)
    a = rich_stone(64, 48, STONE, seed=7, course=(48, 49), block=(64, 65), streaks=True); im = Image.fromarray(a); d = ImageDraw.Draw(im)
    for y in range(6, 44, 4):
        x = 5
        while x < 58:
            w = int(rng.integers(4, 12)); d.line([x, y, min(58, x + w), y], fill=PAL['D']); x += w + 3
    d.rectangle([0, 0, 63, 47], outline=PAL['L'])
    P['names_wall'] = outline(im)
    # brazier 16x24
    im = canvas(16, 24); d = ImageDraw.Draw(im)
    d.polygon([(1, 8), (14, 8), (11, 14), (4, 14)], fill=PAL['G']); d.line([1, 8, 14, 8], fill=PAL['l'])
    d.line([7, 14, 7, 22], fill=PAL['G'], width=2); d.line([3, 23, 12, 23], fill=PAL['G'])
    d.polygon([(4, 8), (6, 2), (8, 5), (10, 1), (12, 8)], fill=PAL['O1']); d.polygon([(6, 8), (8, 4), (10, 8)], fill=PAL['O3'])
    P['brazier'] = outline(im)
    # choir bench with music stand 40x20
    im = canvas(40, 20); d = ImageDraw.Draw(im)
    d.rectangle([0, 10, 39, 12], fill=PAL['M2']); d.line([0, 10, 39, 10], fill=PAL['M4'])
    for x in (2, 36): d.rectangle([x, 13, x + 2, 19], fill=PAL['M1'])
    d.line([20, 0, 20, 10], fill=PAL['M1']); d.polygon([(14, 0), (26, 0), (25, 4), (15, 4)], fill=PAL['W'])
    P['choir_bench'] = outline(im)
    return P

# ======================= CISTERNS
def cistern_backgrounds(W, H):
    yy, xx = np.mgrid[0:H, 0:W]
    wl = int(H * 0.72)   # waterline
    far = np.zeros((H, W, 4), np.uint8)
    for y in range(H): far[y] = [PAL['B0'], PAL['B1'], PAL['B1'], PAL['B2'], PAL['B1']][min(4, y * 5 // H)]
    # forest of columns receding (3 depths), arches between them, mirrored in the water
    for depth, (sp, cw, col, top_arch) in enumerate(((34, 6, PAL['B2'], PAL['B2']), (58, 10, PAL['B3'], PAL['B3']))):
        off = int(rng.integers(0, sp))
        for x in range(-sp + off, W + sp, sp):
            far[int(H * 0.12):wl, x:x + cw] = col
            far[int(H * 0.12):wl, x:x + 1] = PAL['B4'] if depth else PAL['B3']
            # capital
            far[int(H * 0.12) + 4:int(H * 0.12) + 7, x - 2:x + cw + 2] = PAL['B4'] if depth else PAL['B3']
        arcs = np.zeros((H, W), bool)
        for x in range(-sp + off, W + sp, sp):
            arcs |= lancet_mask(H, W, x + cw, x + sp, int(H * 0.12) + sp // 2, int(H * 0.12) + sp)
        band = (yy < int(H * 0.12) + sp // 2 + 2) & ~arcs
        far[band & (yy > 0)] = col
    # water: mirror above-water part, darken, add ripple shifts
    above = far[:wl].copy()
    refl = above[::-1][:H - wl].astype(np.float32)
    for i in range(refl.shape[0]):
        shift = int(2 * np.sin(i * 0.7))
        refl[i] = np.roll(refl[i], shift, axis=0)
    refl[..., :3] = refl[..., :3] * 0.55 + np.array(PAL['B1'][:3]) * 0.45
    far[wl:] = refl.astype(np.uint8)
    far[wl] = PAL['B4']
    f = far.astype(np.float32); k = (0.5 + 0.5 * np.clip(yy / (H * 0.7), 0, 1))[..., None]; f[..., :3] *= k
    far = np.clip(f, 0, 255).astype(np.uint8)
    for _ in range(140):  # glints
        x, y = int(rng.uniform(0, W)), int(rng.uniform(wl + 2, H))
        far[y, x:x + int(rng.integers(2, 6))] = PAL['B4']
    far = Image.fromarray(far)
    # mid: big near columns standing in the water, with damp masonry and waterline stain
    mid = np.zeros((H, W, 4), np.uint8)
    for px in (90, 330, 570):
        tex = rich_stone(36, H, BLUE, seed=px, course=(10, 14), block=(18, 36), moss=hx('2f3a2c'))
        tex[:, 0:2] = PAL['B3']; tex[:, -2:] = PAL['B0']
        tex[wl - 6:wl, :] = (tex[wl - 6:wl].astype(np.float32) * [0.8, 0.9, 0.85, 1]).astype(np.uint8)
        x0 = px - 18
        mid[:wl, max(0, x0):x0 + 36] = tex[:wl, max(0, -x0):]
        r = tex[:wl][::-1][:H - wl].astype(np.float32); r[..., :3] *= 0.5
        mid[wl:, max(0, x0):x0 + 36] = r.astype(np.uint8)[:, max(0, -x0):]
    mid = Image.fromarray(mid)
    return far, mid

def water_strip(t, w=64):
    """Animated water surface strip 64x12 (tile horizontally), 4 frames."""
    im = canvas(w, 12); d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w - 1, 11], fill=PAL['B1'][:3] + (200,))
    for x in range(w):
        y = int(1.5 + 1.5 * np.sin((x / w) * 4 * np.pi + t * np.pi / 2))
        d.point((x, y), fill=PAL['B4']);
        if (x + t * 3) % 11 == 0: d.line([x, y + 4, x + 3, y + 4], fill=PAL['B3'])
    return im

def boat():
    im = canvas(72, 22); d = ImageDraw.Draw(im)
    d.polygon([(0, 6), (71, 6), (64, 18), (8, 18)], fill=PAL['M2'])
    d.line([0, 6, 71, 6], fill=PAL['M4']); d.line([2, 9, 69, 9], fill=PAL['M1']); d.line([6, 14, 66, 14], fill=PAL['M1'])
    d.polygon([(8, 18), (64, 18), (60, 21), (12, 21)], fill=PAL['M0'])
    d.rectangle([30, 3, 42, 6], fill=PAL['M1'])  # thwart
    d.line([50, 0, 62, 12], fill=PAL['M3'])       # oar
    d.rectangle([12, 1, 15, 6], fill=PAL['Y1']); d.rectangle([13, 2, 14, 5], fill=PAL['O2'])  # lantern in the boat
    return outline(im)

def floating_candle(t):
    """Candle on a small float + its broken reflection in the water below (pivot = waterline)."""
    im = canvas(10, 30); d = ImageDraw.Draw(im)
    d.ellipse([0, 8, 9, 11], fill=PAL['M2']); d.rectangle([3, 3, 6, 9], fill=PAL['W'])
    d.point((4, 2 - (t % 2)), fill=PAL['O3']); d.point((5, 2), fill=PAL['O2'])
    for i, y in enumerate(range(13, 30, 2)):
        w = max(1, 4 - i // 2); x = 5 - w // 2 + int(np.sin(y * 0.8 + t * 1.5) * 1.5)
        d.line([x, y, x + w, y], fill=(PAL['O2'] if i < 3 else PAL['O1'])[:3] + (220 - i * 22,))
    return im

def mooring_post():
    im = canvas(8, 40); d = ImageDraw.Draw(im)
    d.rectangle([2, 0, 5, 39], fill=PAL['M1']); d.line([2, 0, 2, 39], fill=PAL['M3'])
    d.rectangle([1, 8, 6, 10], fill=PAL['G']); d.line([6, 9, 7, 14], fill=PAL['l'])
    return outline(im)

def steps():
    """Stone stairs descending into water 48x32."""
    im = canvas(48, 32); d = ImageDraw.Draw(im)
    for i in range(4):
        x0 = i * 10
        d.rectangle([x0, i * 8, 47, i * 8 + 7], fill=PAL['g']); d.line([x0, i * 8, 47, i * 8], fill=PAL['L'])
        d.line([x0, i * 8, x0, i * 8 + 7], fill=PAL['l'])
    return outline(im)

def build(out):
    W, H = 640, 360
    from church import glow as _g
    hall = hall_tiles()
    for area, (bgf, props) in {'church_court': (court_backgrounds, court_props), 'cistern_halls': (cistern_backgrounds, None)}.items():
        for k in ('tiles', 'props', 'backgrounds'): os.makedirs(f'{out}/{k}/{area}', exist_ok=True)
        far, mid = bgf(W, H)
        far.save(f'{out}/backgrounds/{area}/far.png'); mid.save(f'{out}/backgrounds/{area}/mid.png')
    P = court_props()
    for n, im in P.items(): im.save(f'{out}/props/church_court/{n}.png')
    pd = f'{out}/props/cistern_halls'
    boat().save(f'{pd}/boat.png'); mooring_post().save(f'{pd}/mooring_post.png'); steps().save(f'{pd}/steps_into_water.png')
    write_sheet({'idle': ([water_strip(t) for t in range(4)], 5, True)}, 64, 12, [0, 0], f'{pd}/water_surface')
    write_sheet({'idle': ([floating_candle(t) for t in range(4)], 4, True)}, 10, 30, [5, 11], f'{pd}/floating_candle')
    # demos
    from hero48 import frame as hf
    from npc import tessa_frame
    demos = {}
    for area in ('church_court', 'cistern_halls'):
        sc = Image.open(f'{out}/backgrounds/{area}/far.png').convert('RGBA'); sc.alpha_composite(Image.open(f'{out}/backgrounds/{area}/mid.png'))
        demos[area] = sc
    sc = demos['church_court']; fy = 288
    for x in range(0, W, T):
        for y in range(fy, H, T): sc.alpha_composite(Image.fromarray(hall['floor_top_%d' % (x // T % 3)] if y == fy else hall['floor_fill_%d' % ((x + y) // T % 3)]), (x, y))
    sc.alpha_composite(P['court_gates'], (260, 190)); sc.alpha_composite(P['names_wall'], (40, fy - 60)); sc.alpha_composite(P['book_of_arrivals'], (120, fy - 40))
    for bx in (226, 400): sc.alpha_composite(P['brazier'], (bx, fy - 24)); sc = glow(sc, bx + 7, fy - 20, 40, PAL['O1'], 0.45)
    sc.alpha_composite(P['choir_bench'], (520, fy - 20))
    sc.alpha_composite(hf(), (150, fy - 54))
    demos['church_court'] = sc
    sc = demos['cistern_halls']; wl = int(H * 0.72)
    for x in range(0, 200, T):
        for y in range(wl - 8, H, T): sc.alpha_composite(Image.fromarray(hall['floor_top_%d' % (x // T % 3)] if y == wl - 8 else hall['floor_fill_%d' % ((x + y) // T % 3)]), (x, y))
    sc.alpha_composite(steps(), (200, wl - 8)); sc.alpha_composite(mooring_post(), (250, wl - 28))
    for x in range(0, W, 64): sc.alpha_composite(water_strip(x // 64 % 4), (x, wl + 2)) if x > 240 else None
    sc.alpha_composite(boat(), (300, wl - 10))
    for x in (420, 470, 540, 600):
        sc.alpha_composite(floating_candle(x % 4), (x, wl - 6 + x % 3)); sc = glow(sc, x + 4, wl - 4, 26, PAL['O1'], 0.4)
    sc.alpha_composite(tessa_frame(), (140, wl - 8 - 46)); sc.alpha_composite(hf(), (90, wl - 8 - 54))
    demos['cistern_halls'] = sc
    return demos

if __name__ == '__main__':
    out = sys.argv[1]
    for k, im in build(out).items(): im.save(f'{out}/../{k}_demo.png')
