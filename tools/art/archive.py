"""Part II, the Archive: copyists_quarter (warm living quarter inside the stacks) and reading_rooms
(the brightest place in the game). Backgrounds far/mid/near/fg (+ light_shafts for reading rooms),
tilesets, props, NPCs noema + stranger, portraits.

usage: python3 archive.py <out_sprites_dir>
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline, hx
from scene import lancet_mask
from mech import write_sheet
from npc import shade_pass
import deco
from deco import chain, lantern, catenary, rim_light, SIL, SIL2

P = PAL
W, H = 640, 360
BOOKS = ['R1', 'R2', 'R0', 'B2', 'B3', 'B1', 'M1', 'M2', 'M3', 'Y0', 'Y1', 'G', 'g', 'V2', 'V3', 'A1', 'A2']
for k, v in {'V0': '1b211e', 'V1': '29322c', 'V2': '3b463c', 'V3': '55604f', 'V4': '737a62',
             'A0': '3a2a1a', 'A1': '5a4128', 'A2': '7a5a36', 'A3': '9c7a4c'}.items():
    P.setdefault(k, hx(v))

def tint(img, col, k):
    a = np.array(img).astype(np.float32)
    for c in range(3): a[..., c] = a[..., c] + (col[c] - a[..., c]) * k
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))

def shade(c, f):
    return tuple(int(min(255, v * f)) for v in c[:3]) + (255,)

# ---------------------------------------------------------------- bookshelf texture

def shelves(w, h, seed, shelf_h=22, post_every=96, wood=('M0', 'M1', 'M2', 'M3'), gaps=0.04):
    rng = np.random.default_rng(seed)
    img = canvas(w, h, P['K']); d = ImageDraw.Draw(img)
    w0, w1, w2, w3 = (P[c] for c in wood)
    for y0 in range(0, h, shelf_h):
        # back of the shelf
        d.rectangle([0, y0, w, y0 + shelf_h], fill=P['K'])
        x = 0; base = y0 + shelf_h - 3
        while x < w:
            r = rng.random()
            if r < gaps:
                x += int(rng.integers(4, 12)); continue
            if r < gaps + 0.05:   # horizontal stack
                sw = int(rng.integers(10, 16)); n = int(rng.integers(2, 5)); yy = base
                for _ in range(n):
                    c = P[BOOKS[int(rng.integers(0, len(BOOKS)))]]; th = int(rng.integers(2, 4))
                    d.rectangle([x, yy - th, x + sw - int(rng.integers(0, 3)), yy - 1], fill=c)
                    d.line([x, yy - th, x + sw - 2, yy - th], fill=shade(c, 1.3)); yy -= th
                x += sw + 1; continue
            bw = int(rng.integers(2, 6)); bh = int(rng.integers(shelf_h - 11, shelf_h - 4))
            c = P[BOOKS[int(rng.integers(0, len(BOOKS)))]]
            lean = rng.random() < 0.04
            if lean:
                d.polygon([(x, base), (x + bw, base), (x + bw + 4, base - bh), (x + 4, base - bh)], fill=c); x += bw + 5; continue
            d.rectangle([x, base - bh, x + bw - 1, base - 1], fill=c)
            d.line([x, base - bh, x, base - 1], fill=shade(c, 1.3))
            if bw > 2: d.line([x + bw - 1, base - bh, x + bw - 1, base - 1], fill=shade(c, 0.7))
            if rng.random() < 0.5:
                g = P['Y1'] if rng.random() < 0.7 else P['Y2']
                for by in (base - bh + 2, base - 4):
                    d.line([x + (1 if bw > 2 else 0), by, x + bw - 2 if bw > 2 else x + bw - 1, by], fill=g)
            if rng.random() < 0.25 and bw > 3: d.point((x + bw // 2, base - bh // 2), fill=P['Y2'])
            x += bw + (1 if rng.random() < 0.15 else 0)
        # plank
        d.rectangle([0, y0 + shelf_h - 3, w, y0 + shelf_h - 1], fill=w2)
        d.line([0, y0 + shelf_h - 3, w, y0 + shelf_h - 3], fill=w3)
        d.line([0, y0 + shelf_h - 1, w, y0 + shelf_h - 1], fill=w0)
    for px in range(int(rng.integers(0, post_every)), w, post_every):
        d.rectangle([px, 0, px + 6, h], fill=w1); d.line([px, 0, px, h], fill=w3); d.line([px + 6, 0, px + 6, h], fill=w0)
        for y0 in range(0, h, shelf_h * 2): d.point((px + 3, y0 + 8), fill=P['Y1'])
    return img

def ladder(d, x, y0, y1, lean=10, col=('M1', 'M3')):
    d.line([x, y1, x + lean, y0], fill=P[col[0]], width=2); d.line([x + 10, y1, x + 10 + lean, y0], fill=P[col[0]], width=2)
    for y in range(y0 + 4, y1, 7):
        t = (y1 - y) / max(1, y1 - y0)
        d.line([x + 1 + lean * t, y, x + 9 + lean * t, y], fill=P[col[1]])
    d.ellipse([x - 2, y1 - 2, x + 2, y1 + 2], fill=P['G']); d.ellipse([x + 8, y1 - 2, x + 12, y1 + 2], fill=P['G'])

def walkway(d, x0, x1, y, rail=True, col=('M0', 'M1', 'M2', 'M3')):
    d.rectangle([x0, y, x1, y + 5], fill=P[col[1]]); d.line([x0, y, x1, y], fill=P[col[3]]); d.line([x0, y + 5, x1, y + 5], fill=P[col[0]])
    for bx in range(x0 + 6, x1, 24):
        d.line([bx, y + 6, bx + 8, y + 16], fill=P[col[0]], width=2)
    if rail:
        d.line([x0, y - 14, x1, y - 14], fill=P[col[2]], width=2)
        for bx in range(x0, x1 + 1, 12): d.line([bx, y - 14, bx, y], fill=P[col[1]])

# ---------------------------------------------------------------- COPYISTS' QUARTER

def copyists_backgrounds():
    # far: a deep well of shelves, cold blue, tiny warm windows of other living niches
    far = shelves(W, H, 1, shelf_h=14, post_every=60)
    far = tint(far, P['B1'], 0.62)
    d = ImageDraw.Draw(far)
    rng = np.random.default_rng(3)
    for y in (70, 150, 236):
        walkway(d, 0, W, y, rail=True, col=('B0', 'B1', 'B2', 'B2'))
    for _ in range(14):
        x, y = int(rng.integers(10, W - 20)), int(rng.choice([40, 120, 206, 290]))
        d.rectangle([x, y, x + 9, y + 12], fill=P['Y0']); d.rectangle([x + 2, y + 3, x + 7, y + 12], fill=P['O1'])
        d.point((x + 4, y + 6), fill=P['O2'])
    far = deco.lit(far, [(x, y) for x, y in [(80, 46), (300, 126), (520, 212)]], 40, P['O1'], 0.12)
    # vertical haze toward the bottom of the well
    a = np.array(far).astype(np.float32)
    for y in range(H): a[y, :, :3] = a[y, :, :3] * (1 - 0.35 * (y / H)) + np.array(P['B1'][:3]) * 0.35 * (y / H)
    far = Image.fromarray(a.astype(np.uint8))

    # mid: two great shelf-towers with living niches carved into them, bridges, ladders
    mid = canvas(W, H); dm = ImageDraw.Draw(mid)
    tex = shelves(W, H, 7, shelf_h=22, post_every=80)
    tex = tint(tex, P['B1'], 0.25)
    m = np.zeros((H, W), bool)
    m[:, 0:170] = True; m[:, 470:W] = True
    a = np.array(mid); t = np.array(tex); a[m] = t[m]; mid = Image.fromarray(a); dm = ImageDraw.Draw(mid)
    lights = []
    # living niches (warm alcoves): curtain, bed, little lamp, hanging cloth
    for (x, y, w, h) in ((20, 60, 70, 56), (500, 40, 80, 64), (520, 200, 70, 56), (60, 220, 80, 60)):
        dm.rectangle([x - 4, y - 4, x + w + 4, y + h + 3], fill=P['M1'])
        dm.rectangle([x, y, x + w, y + h], fill=P['A0'])
        dm.rectangle([x, y, x + w, y + 6], fill=P['M0'])
        # bed / mattress
        dm.rectangle([x + 4, y + h - 14, x + w - 22, y + h - 4], fill=P['M2']); dm.rectangle([x + 4, y + h - 14, x + w - 22, y + h - 12], fill=P['W'])
        dm.rectangle([x + 6, y + h - 18, x + 16, y + h - 14], fill=P['L'])  # pillow
        dm.rectangle([x + 18, y + h - 12, x + w - 22, y + h - 6], fill=P['R1'])  # blanket
        # tiny desk + lamp
        dm.rectangle([x + w - 18, y + h - 16, x + w - 4, y + h - 14], fill=P['M3']); dm.line([x + w - 16, y + h - 14, x + w - 16, y + h], fill=P['M1'])
        dm.rectangle([x + w - 12, y + h - 22, x + w - 9, y + h - 17], fill=P['O2']); dm.point((x + w - 11, y + h - 24), fill=P['O3'])
        lights.append((x + w - 11, y + h - 20))
        # books & papers pinned on the back wall
        for k in range(4): dm.rectangle([x + 10 + k * 9, y + 12, x + 16 + k * 9, y + 20], fill=P['W'] if k % 2 else P['L'])
        # half-drawn curtain
        for cx in range(x, x + 14):
            dm.line([cx, y + 4, cx + (2 if cx % 3 == 0 else 0), y + h], fill=P['R2'] if cx % 3 else P['R1'])
        dm.line([x - 2, y + 3, x + w + 2, y + 3], fill=P['Y1'])
    # bridges between the towers and ladders
    walkway(dm, 160, 480, 150); walkway(dm, 160, 480, 270, rail=False)
    ladder(dm, 172, 152, 270, 8); ladder(dm, 430, 30, 150, -6)
    # drying lines across the gap (handled in near too, these are deeper)
    for (lx, ly) in catenary(dm, 170, 470, 100, 18, P['g'], True, step=14):
        dm.rectangle([lx - 3, ly + 1, lx + 3, ly + 9], fill=P['L'] if lx % 28 else P['W'])
        dm.line([lx - 2, ly + 4, lx + 2, ly + 4], fill=P['g'])
    mid = deco.outline_soft(mid)
    mid = deco.lit(mid, lights, 36, P['O1'], 0.32)
    return far, mid

def copyists_near():
    near = canvas(W, H); d = ImageDraw.Draw(near)
    L = []
    for x0, x1, y, sag in ((0, 260, 30, 34), (300, 640, 20, 40)):
        for (lx, ly) in catenary(d, x0, x1, y, sag, P["G"], True, step=19):
            c = P['W'] if (lx // 12) % 3 else P['L']
            d.rectangle([lx - 4, ly + 1, lx + 4, ly + 12], fill=c)
            for k in range(3): d.line([lx - 3, ly + 4 + k * 3, lx + 2 - (k % 2) * 2, ly + 4 + k * 3], fill=P['g'])
            d.point((lx, ly), fill=P['M2'])
    for x, ln in ((120, 80), (420, 60), (600, 100)):
        chain(d, x, 0, ln); lantern(near, x, ln); L.append((x, ln + 9))
    near = deco.outline_soft(near)
    return deco.lit(near, L, 30, P['O1'], 0.3)

def copyists_fg():
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    d.rectangle([0, 0, 26, H], fill=SIL)
    for y in range(0, H, 22): d.rectangle([26, y + 18, 44, y + 21], fill=SIL)
    rng = np.random.default_rng(5)
    for x0 in (40, 520):  # piles of books
        x = x0
        while x < x0 + 110:
            n = int(rng.integers(3, 9)); yy = H
            for _ in range(n):
                bw = int(rng.integers(12, 22)); th = int(rng.integers(3, 6)); off = int(rng.integers(-2, 3))
                d.rectangle([x + off, yy - th, x + off + bw, yy], fill=SIL if rng.random() < 0.7 else SIL2); yy -= th
            x += int(rng.integers(16, 26))
    deco.fg_chain_hook(d, W - 40, 90)
    return rim_light(fg, hx('4a3424'), 'top')

def copyists_props():
    pr = {}
    # copy desk: slanted writing desk, open book, inkwell, quill, candle
    im = canvas(56, 40); d = ImageDraw.Draw(im)
    d.polygon([(4, 18), (50, 12), (50, 16), (4, 22)], fill=P['M2']); d.line([4, 18, 50, 12], fill=P['M4'])
    d.rectangle([6, 22, 9, 39], fill=P['M1']); d.rectangle([45, 16, 48, 39], fill=P['M1']); d.line([7, 33, 46, 33], fill=P['M0'], width=2)
    d.polygon([(14, 16), (28, 14), (28, 18), (14, 20)], fill=P['W']); d.polygon([(28, 14), (42, 12), (42, 16), (28, 18)], fill=P['L'])
    for k in range(3): d.line([16, 17 + 0 - k * 0, 26, 15 + 0], fill=P['g']) if k == 0 else None
    d.line([30, 15, 40, 14], fill=P['g'])
    d.rectangle([44, 7, 47, 11], fill=P['K']); d.point((45, 7), fill=P['B4'])
    d.line([46, 7, 50, 0], fill=P['W']); d.point((50, 0), fill=P['L'])
    d.rectangle([5, 9, 7, 16], fill=P['W']); d.point((6, 7), fill=P['O2']); d.point((6, 8), fill=P['O3']); d.point((6, 6), fill=P['O1'])
    d.rectangle([3, 16, 9, 17], fill=P['Y1'])
    pr['copy_desk'] = deco.lit(outline(im), [(6, 7)], 18, P['O1'], 0.35)
    # tall pile of books
    im = canvas(24, 36); d = ImageDraw.Draw(im); rng = np.random.default_rng(8); yy = 35
    while yy > 4:
        bw = int(rng.integers(14, 21)); th = int(rng.integers(3, 6)); x = int(rng.integers(0, 22 - bw + 1))
        c = P[BOOKS[int(rng.integers(0, len(BOOKS)))]]
        d.rectangle([x, yy - th, x + bw, yy], fill=c); d.line([x, yy - th, x + bw, yy - th], fill=shade(c, 1.3))
        d.line([x + bw, yy - th, x + bw, yy], fill=P['W']); yy -= th + 1
    pr['book_pile'] = outline(im)
    # rolling ladder (props layer, can be decorative climbable)
    im = canvas(28, 96); d = ImageDraw.Draw(im); ladder(d, 4, 2, 92, 10); pr['rolling_ladder'] = outline(im)
    # basket of scrolls
    im = canvas(22, 22); d = ImageDraw.Draw(im)
    for k, x in enumerate((5, 8, 11, 14, 17)):
        d.line([x, 2 + k % 2 * 2, x - 1, 14], fill=P['W'], width=2); d.point((x, 2 + k % 2 * 2), fill=P['L'])
    d.polygon([(2, 10), (20, 10), (18, 21), (4, 21)], fill=P['A1'])
    for y in (12, 15, 18): d.line([3, y, 19, y], fill=P['A2'])
    pr['scroll_basket'] = outline(im)
    # stool
    im = canvas(16, 16); d = ImageDraw.Draw(im)
    d.rectangle([1, 4, 14, 6], fill=P['M3']); d.line([3, 7, 1, 15], fill=P['M1'], width=2); d.line([12, 7, 14, 15], fill=P['M1'], width=2); d.line([3, 11, 12, 11], fill=P['M0'])
    pr['stool'] = outline(im)
    # ink shelf with jars
    im = canvas(32, 24); d = ImageDraw.Draw(im)
    d.rectangle([0, 10, 31, 12], fill=P['M2']); d.rectangle([0, 22, 31, 23], fill=P['M2'])
    for i, c in enumerate(('K', 'R1', 'B2', 'K', 'V2')):
        x = 2 + i * 6; d.rectangle([x, 4, x + 4, 9], fill=P[c]); d.point((x + 1, 5), fill=P['B4']); d.rectangle([x + 1, 3, x + 3, 3], fill=P['A2'])
    for i in range(4): d.rectangle([3 + i * 7, 15, 8 + i * 7, 21], fill=P['W'] if i % 2 else P['L'])
    pr['ink_shelf'] = outline(im)
    return pr

# ---------------------------------------------------------------- READING ROOMS (brightest place)

LIGHT = [hx('3c4a5e'), hx('586b80'), hx('7b8fa0'), hx('a2b2bd'), hx('c8d2d4'), hx('ece8dc')]

def reading_backgrounds():
    far = canvas(W, H)
    a = np.array(far)
    for y in range(H):
        t = y / H; a[y] = LIGHT[3] if t < 0.5 else LIGHT[2]
    far = Image.fromarray(a); d = ImageDraw.Draw(far)
    # far wall with tall windows full of sourceless light
    a = np.array(far)
    for x0 in range(10, W, 90):
        m = lancet_mask(H, W, x0, x0 + 50, 70, 280)
        a[m] = LIGHT[5]
        mi = lancet_mask(H, W, x0 + 4, x0 + 46, 76, 276)
        a[m & ~mi] = LIGHT[4]
    far = Image.fromarray(a); d = ImageDraw.Draw(far)
    for x0 in range(10, W, 90):   # mullions & tracery
        d.line([x0 + 25, 40, x0 + 25, 280], fill=LIGHT[3]); d.line([x0 + 4, 180, x0 + 46, 180], fill=LIGHT[3])
        d.ellipse([x0 + 17, 52, x0 + 33, 68], outline=LIGHT[3])
    # low shelves along the far wall
    sh = tint(shelves(W, 60, 21, shelf_h=20, post_every=90), LIGHT[2], 0.55)
    far.paste(sh, (0, 290))
    # mid: big arcade of pale stone with deep window bays, gallery up top with balustrade
    mid = canvas(W, H); a = np.array(mid)
    stone = np.zeros((H, W, 4), np.uint8)
    rng = np.random.default_rng(31)
    for y in range(H):
        for x in range(W):
            course = (y // 12); off = (course % 2) * 14
            edge = (y % 12 == 0) or ((x + off) % 28 == 0)
            v = LIGHT[2] if edge else (LIGHT[3] if (x * 7 + y * 3 + course) % 11 else LIGHT[4])
            stone[y, x] = v
    wall = np.zeros((H, W), bool); wall[:, :] = True
    holes = np.zeros((H, W), bool)
    for x0 in range(-60, W + 60, 160):
        holes |= lancet_mask(H, W, x0 + 30, x0 + 130, 150, H)
    gal = np.zeros((H, W), bool); gal[60:84, :] = True
    m = wall & ~holes
    a[m] = stone[m]
    mid = Image.fromarray(a); d = ImageDraw.Draw(mid)
    # arch mouldings
    a = np.array(mid)
    for x0 in range(-60, W + 60, 160):
        ring = lancet_mask(H, W, x0 + 26, x0 + 134, 146, H) & ~lancet_mask(H, W, x0 + 30, x0 + 130, 150, H)
        a[ring] = LIGHT[5]
        ring2 = lancet_mask(H, W, x0 + 22, x0 + 138, 142, H) & ~lancet_mask(H, W, x0 + 26, x0 + 134, 146, H)
        a[ring2] = LIGHT[2]
    mid = Image.fromarray(a); d = ImageDraw.Draw(mid)
    # gallery with balustrade
    d.rectangle([0, 40, W, 46], fill=LIGHT[5]); d.rectangle([0, 46, W, 50], fill=LIGHT[2])
    for bx in range(4, W, 10):
        d.ellipse([bx - 3, 22, bx + 3, 30], fill=LIGHT[4]); d.rectangle([bx - 1, 18, bx + 1, 40], fill=LIGHT[4]); d.ellipse([bx - 3, 30, bx + 3, 38], fill=LIGHT[3])
    d.rectangle([0, 14, W, 18], fill=LIGHT[5])
    # pilaster columns between arches with gilded capitals
    for x0 in range(-60, W + 60, 160):
        cx = x0 + 150
        d.rectangle([cx - 8, 56, cx + 8, H], fill=LIGHT[4]); d.line([cx - 8, 56, cx - 8, H], fill=LIGHT[5]); d.line([cx + 8, 56, cx + 8, H], fill=LIGHT[2])
        for fx in range(cx - 4, cx + 5, 4): d.line([fx, 70, fx, H], fill=LIGHT[3])
        d.rectangle([cx - 11, 52, cx + 11, 58], fill=P['Y2']); d.line([cx - 11, 52, cx + 11, 52], fill=P['Y3'])
        rings = ImageDraw.Draw(mid); deco.rings_sigil(rings, cx, 110, 4, P['Y2'])
    mid = deco.outline_soft(mid)
    # light shafts
    shafts = canvas(W, H); a = np.zeros((H, W, 4), np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    for x0 in range(10, W, 90):
        band = (xx - (x0 + 10) - (yy - 80) * 0.55 >= 0) & (xx - (x0 + 44) - (yy - 80) * 0.55 <= 0) & (yy > 80)
        a[band] = (255, 246, 220, 34)
        core = (xx - (x0 + 20) - (yy - 80) * 0.55 >= 0) & (xx - (x0 + 32) - (yy - 80) * 0.55 <= 0) & (yy > 80)
        a[core] = (255, 248, 226, 52)
    shafts = Image.fromarray(a)
    return far, mid, shafts

def reading_near():
    near = canvas(W, H); d = ImageDraw.Draw(near)
    rng = np.random.default_rng(77)
    for _ in range(260):  # dust motes in the light
        x, y = int(rng.integers(0, W)), int(rng.integers(60, H - 40))
        d.point((x, y), fill=(255, 244, 214, int(rng.integers(90, 220))))
    # unlit brass chandeliers (no need for light here)
    for x in (160, 480):
        d.line([x, 0, x, 70], fill=P['Y1'])
        d.ellipse([x - 22, 70, x + 22, 80], outline=P['Y2']); d.ellipse([x - 14, 66, x + 14, 74], outline=P['Y1'])
        for k in range(-20, 21, 8):
            d.rectangle([k + x - 1, 64 + (abs(k) // 6), k + x + 1, 70 + (abs(k) // 6)], fill=P['W'])
        d.polygon([(x - 4, 80), (x + 4, 80), (x, 88)], fill=P['Y2'])
    return deco.outline_soft(near) if False else near

def reading_fg():
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    S = hx('3a4658'); S2 = hx('465468')
    # armchair silhouette bottom-left, tall plant? (no sun plants -> a stack of folios) bottom-right
    d.rectangle([10, H - 60, 30, H], fill=S); d.rectangle([10, H - 30, 90, H - 18], fill=S)
    d.rectangle([76, H - 42, 92, H], fill=S); d.ellipse([6, H - 70, 34, H - 50], fill=S)
    d.rectangle([14, H - 18, 18, H], fill=S2); d.rectangle([80, H - 18, 84, H], fill=S2)
    yy = H
    for k, bw in enumerate((40, 36, 42, 30, 34, 28)):
        d.rectangle([W - 70 + (k % 2) * 3, yy - 6, W - 70 + bw + (k % 2) * 3, yy], fill=S if k % 2 else S2); yy -= 6
    d.rectangle([W - 12, 0, W, H], fill=S)
    return rim_light(fg, hx('c8d2d4'), 'top')

def reading_props():
    pr = {}
    # armchair (burgundy, worn), faces right
    im = canvas(36, 40); d = ImageDraw.Draw(im)
    d.rounded_rectangle([2, 2, 12, 32], 4, fill=P['R2']); d.line([3, 4, 3, 30], fill=P['R3'])
    d.rectangle([4, 22, 32, 30], fill=P['R2']); d.line([4, 22, 32, 22], fill=P['R3'])
    d.rounded_rectangle([24, 14, 34, 24], 3, fill=P['R1']); d.line([25, 14, 33, 14], fill=P['R3'])
    for x in (6, 16, 26): d.point((x, 26), fill=P['R0'])
    d.rectangle([4, 30, 33, 33], fill=P['M1']); d.line([5, 34, 4, 39], fill=P['M1'], width=2); d.line([31, 34, 32, 39], fill=P['M1'], width=2)
    d.point((8, 10), fill=P['Y2']); d.point((8, 16), fill=P['Y2'])
    pr['armchair'] = outline(im)
    # reading table with lamp and open book
    im = canvas(48, 36); d = ImageDraw.Draw(im)
    d.rectangle([2, 18, 45, 21], fill=P['M3']); d.line([2, 18, 45, 18], fill=P['M4'])
    d.line([6, 22, 6, 35], fill=P['M1'], width=2); d.line([41, 22, 41, 35], fill=P['M1'], width=2); d.line([6, 30, 41, 30], fill=P['M0'])
    d.polygon([(12, 17), (22, 15), (32, 17)], fill=P['W']); d.line([22, 15, 22, 17], fill=P['g'])
    d.rectangle([36, 12, 41, 17], fill=P['R1']); d.rectangle([35, 15, 42, 17], fill=P['B2'])
    d.line([8, 17, 8, 6], fill=P['Y1']); d.polygon([(3, 7), (13, 7), (10, 2), (6, 2)], fill=P['V3']); d.line([3, 7, 13, 7], fill=P['V4'])
    pr['reading_table'] = outline(im)
    # lectern with a huge book
    im = canvas(28, 44); d = ImageDraw.Draw(im)
    d.polygon([(4, 10), (24, 4), (24, 9), (4, 15)], fill=P['M2']); d.rectangle([12, 12, 15, 40], fill=P['M2']); d.line([12, 12, 12, 40], fill=P['M4'])
    d.polygon([(6, 41), (22, 41), (18, 37), (10, 37)], fill=P['M1'])
    d.polygon([(5, 9), (14, 5), (14, 7), (5, 11)], fill=P['W']); d.polygon([(14, 5), (23, 2), (23, 4), (14, 7)], fill=P['L'])
    d.line([14, 7, 15, 13], fill=P['R2'])  # ribbon
    pr['lectern'] = outline(im)
    # book cart
    im = canvas(40, 30); d = ImageDraw.Draw(im)
    d.rectangle([2, 8, 37, 22], fill=P['M1']); d.rectangle([2, 8, 37, 9], fill=P['M3']); d.rectangle([2, 15, 37, 16], fill=P['M2'])
    rng = np.random.default_rng(12); x = 3
    while x < 35:
        bw = int(rng.integers(2, 4)); c = P[BOOKS[int(rng.integers(0, len(BOOKS)))]]
        d.rectangle([x, 2 + int(rng.integers(0, 2)), x + bw - 1, 7], fill=c); x += bw
    for cx in (8, 32): d.ellipse([cx - 3, 23, cx + 3, 29], fill=P['G']); d.point((cx, 26), fill=P['l'])
    pr['book_cart'] = outline(im)
    # window seat with cushion (the stranger's place)
    im = canvas(56, 24); d = ImageDraw.Draw(im)
    d.rectangle([0, 8, 55, 23], fill=LIGHT[3]); d.line([0, 8, 55, 8], fill=LIGHT[5])
    for x in range(4, 52, 12): d.rectangle([x, 12, x + 8, 20], outline=LIGHT[2])
    d.rounded_rectangle([4, 2, 50, 8], 2, fill=P['B3']); d.line([6, 3, 48, 3], fill=P['B4'])
    pr['window_seat'] = outline(im)
    return pr

# ---------------------------------------------------------------- tilesets (same names as temple_hall)

def tileset(kind):
    T = 16; cols = 8; names = ['floor_fill_0', 'floor_top_0', 'floor_fill_1', 'floor_top_1', 'floor_fill_2', 'floor_top_2',
                               'floor_top_left', 'floor_top_right', 'wall_0', 'wall_1', 'wall_2', 'pillar_shaft',
                               'pillar_capital', 'pillar_base', 'ledge_wood', 'balustrade']
    sheet = canvas(cols * T, 2 * T)
    bright = kind == 'reading_rooms'
    wd = ('A0', 'A1', 'A2', 'A3') if not bright else ('M1', 'M2', 'M3', 'M4')
    stone = [P['K'], P['D'], P['G'], P['g']] if not bright else [LIGHT[0], LIGHT[1], LIGHT[2], LIGHT[3]]
    shelf_tex = shelves(64, 32, 40 if bright else 41, shelf_h=16, post_every=200)
    if bright: shelf_tex = tint(shelf_tex, LIGHT[3], 0.2)
    else: shelf_tex = tint(shelf_tex, P['B1'], 0.2)
    def tile(i):
        im = canvas(T, T); d = ImageDraw.Draw(im); n = names[i]
        if n.startswith('floor'):
            # parquet planks over stone sub-floor
            v = int(n[-1]) if n[-1].isdigit() else 0
            d.rectangle([0, 0, 15, 15], fill=stone[1])
            for y in range(0, 16, 4):
                d.rectangle([0, y, 15, y + 2], fill=stone[2]); d.line([0, y, 15, y], fill=stone[3] if y == 0 else stone[2])
                d.point(((y * 5 + v * 3) % 16, y + 1), fill=stone[0])
            if 'top' in n:
                d.rectangle([0, 0, 15, 4], fill=P[wd[1]]); d.line([0, 0, 15, 0], fill=P[wd[3]]); d.line([0, 4, 15, 4], fill=P[wd[0]])
                for x in ((3 + v * 5) % 16, (11 + v * 3) % 16): d.line([x, 1, x, 3], fill=P[wd[0]])
                d.line([0, 2, 15, 2], fill=P[wd[2]])
                if n.endswith('left'): d.line([0, 0, 0, 15], fill=P[wd[3]])
                if n.endswith('right'): d.line([15, 0, 15, 15], fill=P[wd[0]])
        elif n.startswith('wall'):
            v = int(n[-1]); im.paste(shelf_tex.crop((v * 16, 0, v * 16 + 16, 16)))
        elif n == 'pillar_shaft':
            d.rectangle([3, 0, 12, 15], fill=P[wd[1]]); d.line([3, 0, 3, 15], fill=P[wd[3]]); d.line([12, 0, 12, 15], fill=P[wd[0]]); d.line([7, 0, 7, 15], fill=P[wd[0]])
        elif n == 'pillar_capital':
            d.rectangle([3, 6, 12, 15], fill=P[wd[1]]); d.rectangle([0, 2, 15, 6], fill=P[wd[2]]); d.line([0, 2, 15, 2], fill=P[wd[3]]); d.point((7, 4), fill=P['Y2'])
        elif n == 'pillar_base':
            d.rectangle([3, 0, 12, 9], fill=P[wd[1]]); d.rectangle([1, 9, 14, 15], fill=P[wd[2]]); d.line([1, 9, 14, 9], fill=P[wd[3]])
        elif n == 'ledge_wood':
            d.rectangle([0, 0, 15, 4], fill=P[wd[2]]); d.line([0, 0, 15, 0], fill=P[wd[3]]); d.line([0, 4, 15, 4], fill=P[wd[0]])
            d.line([3, 5, 7, 10], fill=P[wd[0]], width=2)
        elif n == 'balustrade':
            d.line([0, 2, 15, 2], fill=P[wd[3]], width=2)
            for x in (3, 11): d.rectangle([x - 1, 4, x + 1, 15], fill=P[wd[1]]); d.ellipse([x - 2, 7, x + 2, 11], fill=P[wd[2]])
        return im
    for i in range(len(names)): sheet.alpha_composite(tile(i), ((i % cols) * T, (i // cols) * T))
    meta = {'tile_size': T, 'columns': cols, 'tiles': {n: i for i, n in enumerate(names)},
            'collision': {n: (n.startswith('floor') or n == 'ledge_wood') for n in names}, 'one_way': ['ledge_wood']}
    return sheet, meta

# ---------------------------------------------------------------- NPCs

def limb(d, p0, p1, col, w=2):
    d.line([p0, p1], fill=col, width=w)

def noema_frame(arm='low', breathe=0, nod=0, bob=0):
    """Elderly copyist: straight back, dark-blue work robe, rolled sleeves with ink-stained cuffs,
    tight grey headscarf, magnifying glass on a cord."""
    im = canvas(32, 48); d = ImageDraw.Draw(im)
    g = 45 - bob; top = 6 + breathe
    hx_ = 15  # head centre
    # robe (long, slightly flared), facing right
    d.polygon([(10, top + 10), (20, top + 10), (22, top + 22), (24, g), (7, g), (9, top + 22)], fill=P['B2'])
    d.polygon([(10, top + 10), (13, top + 10), (12, top + 22), (10, g), (7, g), (9, top + 22)], fill=P['B3'])
    d.line([20, top + 12, 23, g - 1], fill=P['B1'])
    for fx in (13, 17, 20): d.line([fx, top + 24, fx + (fx - 15) // 3, g - 1], fill=P['B1'])
    d.rectangle([9, top + 20, 22, top + 21], fill=P['A1'])  # belt cord
    d.line([21, top + 21, 22, top + 27], fill=P['A1'])
    d.rectangle([8, g - 1, 24, g], fill=P['B1'])
    d.rectangle([10, g + 1, 13, g + 2], fill=P['M0']); d.rectangle([18, g + 1, 22, g + 2], fill=P['M0'])  # shoes
    # back arm (sleeve)
    limb(d, (11, top + 12), (9, top + 21), P['B1'], 3); d.point((9, top + 22), fill=P['S2'])
    # head: narrow face, headscarf tied at the back
    hy = top + nod
    d.ellipse([hx_ - 4, hy, hx_ + 4, hy + 9], fill=P['S3'])
    d.point((hx_ + 3, hy + 4), fill=P['K']); d.point((hx_ + 4, hy + 6), fill=P['S2']); d.line([hx_ + 1, hy + 7, hx_ + 3, hy + 7], fill=P['S1'])
    d.line([hx_ - 1, hy + 5, hx_ - 1, hy + 8], fill=P['S2'])
    d.chord([hx_ - 5, hy - 2, hx_ + 4, hy + 8], 160, 360, fill=P['g'])
    d.polygon([(hx_ - 5, hy + 2), (hx_ - 2, hy + 2), (hx_ - 2, hy + 9), (hx_ - 5, hy + 8)], fill=P['g'])
    d.line([hx_ - 4, hy - 1, hx_ + 2, hy - 1], fill=P['l']); d.point((hx_ - 6, hy + 6), fill=P['G']); d.point((hx_ - 7, hy + 8), fill=P['G'])
    d.rectangle([hx_ - 2, hy + 9, hx_ + 2, top + 11], fill=P['S2'])  # neck
    # magnifier on a cord
    cord_end = (18, top + 18)
    if arm == 'raise':
        cord_end = (hx_ + 6, hy + 5)
    d.line([(hx_ - 1, top + 11), cord_end], fill=P['A2'])
    cx, cy = cord_end
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], outline=P['Y2']); d.point((cx, cy), fill=P['B5'])
    # front arm: rolled sleeve, ink cuff, bare forearm
    sh = (17, top + 12)
    if arm == 'low': el, ha = (18, top + 18), (21, top + 22)
    elif arm == 'raise': el, ha = (21, top + 15), (hx_ + 6, hy + 7)
    elif arm == 'page': el, ha = (20, top + 17), (24, top + 15)
    else: el, ha = (19, top + 18), (23, top + 19)
    limb(d, sh, el, P['B3'], 3)
    d.point(el, fill=P['K']); d.point((el[0] + 1, el[1]), fill=P['D'])  # ink-stained cuff
    limb(d, el, ha, P['S2'], 2); d.point(ha, fill=P['S3'])
    if arm == 'page': d.point((ha[0] + 1, ha[1] - 1), fill=P['S3']); d.point((ha[0], ha[1] - 2), fill=P['S3'])
    a = shade_pass(np.array(im))
    return outline(Image.fromarray(a))

SAND = ['M2', 'M3', 'M4', 'W']

def stranger_frame(state='before', breathe=0, nod=0, talk=False):
    """La, the woman from outside: seated in a worn armchair by the window, a closed book in her lap.
    Faded sand travelling cloak (same cut as the hero's), knitted Archive shawl over it."""
    im = canvas(40, 48); d = ImageDraw.Draw(im)
    g = 46
    # armchair (back on the left, she faces right)
    d.rounded_rectangle([3, 12, 11, g - 8], 3, fill=P['R2']); d.line([4, 14, 4, g - 10], fill=P['R3'])
    d.rectangle([5, g - 16, 34, g - 9], fill=P['R1']); d.line([5, g - 16, 34, g - 16], fill=P['R2'])
    d.rectangle([4, g - 9, 34, g - 7], fill=P['M1']); d.line([6, g - 6, 5, g], fill=P['M1'], width=2); d.line([33, g - 6, 34, g], fill=P['M1'], width=2)
    tense = state == 'after'
    top = 8 + breathe + (-1 if tense else 0)
    # body: sitting, slight lean back when relaxed, upright when tense
    lean = 0 if tense else -1
    d.polygon([(11 + lean, top + 9), (20 + lean, top + 9), (22, g - 16), (10, g - 16)], fill=P['M3'])
    d.line([11 + lean, top + 10, 10, g - 17], fill=P['M4'])
    # thighs + shins (cloak hem over the knees)
    d.polygon([(11, g - 20), (28, g - 19), (29, g - 14), (11, g - 14)], fill=P['M3']); d.line([12, g - 20, 28, g - 19], fill=P['M4'])
    d.line([27, g - 14, 28, g - 3], fill=P['M2'], width=3); d.rectangle([27, g - 3, 31, g - 1], fill=P['A0'])
    d.polygon([(22, g - 19), (30, g - 18), (29, g - 9), (24, g - 10)], fill=P['M2'])
    # knitted shawl (blue-grey) over shoulders, with knit pattern and fringe
    d.polygon([(9 + lean, top + 9), (22 + lean, top + 9), (23, top + 17), (16, top + 21), (9, top + 17)], fill=P['B3'])
    for y in range(top + 11, top + 18, 2):
        for x in range(10, 23, 2): d.point((x + (y // 2) % 2 + lean, y), fill=P['B2'])
    for x in range(11, 22, 2): d.point((x, top + 19 + (1 if x > 15 else 0)), fill=P['B4'])
    # book on lap (closed) + hands
    d.rectangle([17, g - 23, 26, g - 20], fill=P['R0']); d.line([17, g - 23, 26, g - 23], fill=P['R2']); d.line([26, g - 23, 26, g - 20], fill=P['W'])
    if tense:  # hands clenched together on top of the book
        d.rectangle([19, g - 25, 23, g - 22], fill=P['S2']); d.point((20, g - 24), fill=P['S1']); d.point((22, g - 24), fill=P['S1'])
        limb(d, (13, top + 14), (19, g - 23), P['M2'], 2); limb(d, (20, top + 13), (22, g - 24), P['M3'], 2)
    else:      # one hand resting on the cover, the other on the armrest
        d.rectangle([21, g - 24, 24, g - 23], fill=P['S3'])
        limb(d, (19, top + 13), (21, g - 24), P['M3'], 2)
        limb(d, (12, top + 14), (8, g - 18), P['M2'], 2); d.point((8, g - 17), fill=P['S2'])
    # head: dark hair streaked with grey, loose bun; calm face, faint smile
    hx_, hy = 16 + lean, top - 2 + nod
    d.ellipse([hx_ - 4, hy, hx_ + 4, hy + 9], fill=P['S2'])
    d.chord([hx_ - 5, hy - 2, hx_ + 4, hy + 7], 150, 350, fill=P['M1'])
    d.polygon([(hx_ - 5, hy + 1), (hx_ - 1, hy + 1), (hx_ - 2, hy + 10), (hx_ - 5, hy + 9)], fill=P['M1'])
    d.ellipse([hx_ - 8, hy - 1, hx_ - 3, hy + 4], fill=P['M1']); d.point((hx_ - 6, hy), fill=P['l']); d.point((hx_ - 3, hy - 1), fill=P['l'])
    if tense:   # eyes cut toward the door (behind her, to the left), mouth a line
        d.point((hx_ + 1, hy + 4), fill=P['K']); d.line([hx_ + 1, hy + 7, hx_ + 3, hy + 7], fill=P['S1'])
    else:
        d.point((hx_ + 3, hy + 4), fill=P['K']); d.point((hx_ + 2, hy + 7), fill=P['S1']); d.point((hx_ + 3, hy + 6), fill=P['S1'])
        if talk: d.point((hx_ + 3, hy + 7), fill=P['R1'])
    d.point((hx_ + 4, hy + 5), fill=P['S3'])
    a = shade_pass(np.array(im))
    out = outline(Image.fromarray(a))
    if not tense: out = glow(out, 26, 18, 30, P['O2'], 0.10)  # soft warm light
    return out

def npc_sheets(out):
    nm = {'idle': ([noema_frame('low'), noema_frame('low', breathe=1), noema_frame('raise'), noema_frame('raise', breathe=1)], 3, True),
          'idle_pages': ([noema_frame('page'), noema_frame('mid'), noema_frame('page'), noema_frame('mid')], 4, True),
          'talk': ([noema_frame('mid'), noema_frame('mid', nod=1)], 4, True),
          'walk': ([noema_frame('low', bob=b) for b in (0, 1, 1, 0, 0, 1, 1, 0)], 8, True)}
    write_sheet(nm, 32, 48, [15, 46], f'{out}/npc/noema/noema')
    st = {'idle': ([stranger_frame('before'), stranger_frame('before'), stranger_frame('before', breathe=1), stranger_frame('before', breathe=1)], 2, True),
          'idle_after': ([stranger_frame('after'), stranger_frame('after'), stranger_frame('after', breathe=1), stranger_frame('after')], 4, True),
          'talk': ([stranger_frame('before'), stranger_frame('before', nod=1, talk=True)], 4, True),
          'talk_after': ([stranger_frame('after'), stranger_frame('after', nod=1)], 4, True)}
    write_sheet(st, 40, 48, [20, 46], f'{out}/npc/stranger/stranger')
    return nm['idle'][0][0], st['idle'][0][0], st['idle_after'][0][0]

def portraits(out, noema, st, st_after):
    from npc2 import auto_portrait
    os.makedirs(f'{out}/ui', exist_ok=True)
    auto_portrait(noema, mask=False).save(f'{out}/ui/portrait_noema.png')
    auto_portrait(st.crop((2, 0, 34, 48)), mask=False).save(f'{out}/ui/portrait_stranger.png')
    tint(auto_portrait(st_after.crop((2, 0, 34, 48)), mask=False), P['B1'], 0.22).save(f'{out}/ui/portrait_stranger_after.png')

def build(out):
    for area in ('copyists_quarter', 'reading_rooms'):
        for sub in (f'backgrounds/{area}', f'props/{area}', f'tiles/{area}'): os.makedirs(f'{out}/{sub}', exist_ok=True)
    far, mid = copyists_backgrounds()
    bd = f'{out}/backgrounds/copyists_quarter'
    far.save(f'{bd}/far.png'); mid.save(f'{bd}/mid.png'); copyists_near().save(f'{bd}/near.png'); copyists_fg().save(f'{bd}/fg.png')
    for n, im in copyists_props().items(): im.save(f'{out}/props/copyists_quarter/{n}.png')
    far, mid, sh = reading_backgrounds()
    bd = f'{out}/backgrounds/reading_rooms'
    far.save(f'{bd}/far.png'); mid.save(f'{bd}/mid.png'); sh.save(f'{bd}/light_shafts.png'); reading_near().save(f'{bd}/near.png'); reading_fg().save(f'{bd}/fg.png')
    for n, im in reading_props().items(): im.save(f'{out}/props/reading_rooms/{n}.png')
    for area in ('copyists_quarter', 'reading_rooms'):
        s, m = tileset(area); s.save(f'{out}/tiles/{area}/tileset.png')
        json.dump(m, open(f'{out}/tiles/{area}/tileset.json', 'w'), indent=2)
    portraits(out, *npc_sheets(out))

if __name__ == '__main__':
    build(sys.argv[1])
