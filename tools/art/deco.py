"""Overchurch: extra depth layers for every Part I area.

near.png  - detailed decor behind the gameplay plane (chains, lanterns, banners, statues, candelabra,
            pipes, ropes...). Parallax ~0.85. Tiles horizontally.
fg.png    - dark framing silhouettes in FRONT of the gameplay plane (pillars, arches, balustrades,
            grass, branches, beams). Parallax ~1.25. Tiles horizontally; centre band kept clear.

usage: python3 deco.py <out_sprites_dir> [area ...]
"""
import sys, os, math
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline, hx
from scene import lancet_mask

P = PAL
SIL = hx('08090e'); SIL2 = hx('10131c'); RIM = hx('2a3850'); RIMW = hx('3d2a22')

# ---------------------------------------------------------------- small elements

def chain(d, x, y0, y1, col=P['g'], hi=P['l']):
    for y in range(y0, y1):
        k = (y - y0) % 4
        if k == 0: d.point((x, y), fill=hi)
        elif k == 1 or k == 3: d.point((x - 1, y), fill=col); d.point((x + 1, y), fill=col)
        else: d.point((x, y), fill=P['D'])

def lantern(img, x, y, lit=True, scale=1):
    """Hanging iron cage lantern, top hook at (x,y). Returns bottom y."""
    d = ImageDraw.Draw(img); s = scale
    d.polygon([(x - 3 * s, y + 3 * s), (x + 3 * s, y + 3 * s), (x, y)], fill=P['D'])
    d.rectangle([x - 4 * s, y + 3 * s, x + 4 * s, y + 4 * s], fill=P['G'])
    body = [x - 3 * s, y + 5 * s, x + 3 * s, y + 13 * s]
    d.rectangle(body, fill=P['O2'] if lit else P['B2'])
    if lit:
        d.rectangle([x - 1 * s, y + 7 * s, x + 1 * s, y + 11 * s], fill=P['O3'])
    for bx in (x - 3 * s, x, x + 3 * s):
        d.line([bx, y + 5 * s, bx, y + 13 * s], fill=P['K'])
    d.rectangle([x - 4 * s, y + 13 * s, x + 4 * s, y + 14 * s], fill=P['G'])
    d.point((x, y + 15 * s), fill=P['g'])
    return y + 15 * s

def censer(img, x, y):
    d = ImageDraw.Draw(img)
    d.ellipse([x - 5, y, x + 5, y + 8], fill=P['Y0'])
    d.arc([x - 5, y, x + 5, y + 8], 200, 340, fill=P['Y2'])
    d.rectangle([x - 5, y + 3, x + 5, y + 4], fill=P['Y1'])
    for i in range(-3, 4, 2): d.point((x + i, y + 6), fill=P['O1'])
    d.polygon([(x - 3, y), (x + 3, y), (x, y - 4)], fill=P['Y1'])
    # smoke wisps
    for k in range(10):
        sx = x + int(2 * math.sin(k * 0.9)); d.point((sx, y - 6 - k * 2), fill=P['B4'] if k < 5 else P['B3'])

def rings_sigil(d, cx, cy, r, col):
    for dx in (-r, 0, r):
        d.ellipse([cx + dx - r + 1, cy - r + 1 + (0 if dx == 0 else 2), cx + dx + r - 1, cy + r - 1 + (0 if dx == 0 else 2)], outline=col)

def banner(img, x, y, w, h, seed=0, cloth=('R0', 'R1', 'R2', 'R3')):
    """Long hanging banner with gold trim, three-ring sigil, torn tail. (x,y) = rod centre."""
    rng = np.random.default_rng(seed); d = ImageDraw.Draw(img)
    c0, c1, c2, c3 = (P[c] for c in cloth)
    d.line([x - w // 2 - 4, y, x + w // 2 + 4, y], fill=P['Y1'], width=2)
    d.point((x - w // 2 - 5, y), fill=P['Y3']); d.point((x + w // 2 + 5, y), fill=P['Y3'])
    x0, x1 = x - w // 2, x + w // 2
    # cloth with folds (vertical shading bands)
    for xx in range(x0, x1 + 1):
        t = (xx - x0) / max(1, w)
        fold = math.sin(t * math.pi * 3 + seed)
        col = c3 if fold > 0.6 else c2 if fold > -0.1 else c1 if fold > -0.7 else c0
        tail = h - int(abs((xx - x) / (w / 2 + 0.01)) * -8) if False else h
        # swallow tail cut
        cut = int(10 * (1 - abs((xx - x) / (w / 2 + 0.01))))
        bottom = y + 2 + h - cut + int(rng.integers(0, 2))
        d.line([xx, y + 2, xx, bottom], fill=col)
    # trim
    d.line([x0, y + 2, x0, y + h - 10], fill=P['Y1']); d.line([x1, y + 2, x1, y + h - 10], fill=P['Y0'])
    d.line([x0, y + 5, x1, y + 5], fill=P['Y1'])
    d.line([x0 + 2, y + h - 18, x1 - 2, y + h - 18], fill=P['Y0'])
    rings_sigil(d, x, y + 20 + h // 6, max(3, w // 8), P['Y2'])
    # small embroidered lozenges
    for yy in range(y + 40 + h // 6, y + h - 24, 9):
        d.point((x, yy), fill=P['Y1']); d.point((x - 1, yy + 1), fill=P['Y0']); d.point((x + 1, yy + 1), fill=P['Y0'])
    # moth holes
    for _ in range(w // 6):
        hx_, hy_ = int(rng.integers(x0 + 2, x1 - 1)), int(rng.integers(y + 30, y + h - 14))
        d.point((hx_, hy_), fill=(0, 0, 0, 0))

def statue(img, x, base, h=70, stone=('B1', 'B2', 'B3', 'B4'), lit_left=True):
    """Hooded robed figure holding a bowl, on a plinth. Centre x, plinth bottom at base."""
    d = ImageDraw.Draw(img); s0, s1, s2, s3 = (P[c] for c in stone)
    pw = h // 4
    d.rectangle([x - pw, base - 8, x + pw, base], fill=s1); d.line([x - pw, base - 8, x + pw, base - 8], fill=s3)
    d.rectangle([x - pw + 2, base - 12, x + pw - 2, base - 8], fill=s2)
    top = base - 12 - h; w = h // 6
    robe = [(x - w - 3, base - 12), (x - w, top + h // 3), (x - w + 1, top + 10), (x, top + 2),
            (x + w - 1, top + 10), (x + w, top + h // 3), (x + w + 3, base - 12)]
    d.polygon(robe, fill=s1)
    # folds
    for i, fx in enumerate(range(x - w + 1, x + w, 3)):
        d.line([fx, top + h // 3, fx + (i % 2) - 1, base - 13], fill=s0 if i % 2 else s2)
    # lit side
    side = x - w if lit_left else x + w
    d.line([side, top + 12, side - (2 if lit_left else -2), base - 13], fill=s3)
    # hood
    d.polygon([(x - 5, top + 12), (x - 6, top + 4), (x, top - 2), (x + 6, top + 4), (x + 5, top + 12)], fill=s2)
    d.polygon([(x - 3, top + 11), (x - 3, top + 5), (x + 3, top + 5), (x + 3, top + 11)], fill=s0)
    d.line([x - 5, top + 4, x - 1, top - 1], fill=s3)
    # hands + bowl
    d.rectangle([x - 4, top + h // 3 + 4, x + 4, top + h // 3 + 7], fill=s2)
    d.chord([x - 7, top + h // 3 - 2, x + 7, top + h // 3 + 6], 0, 180, fill=s3)
    d.line([x - 7, top + h // 3 + 2, x + 7, top + h // 3 + 2], fill=s3)
    # streaks of grime
    for gx in range(x - w, x + w, 4):
        d.line([gx, top + h // 2, gx, top + h // 2 + 8], fill=s0)

def niche(img, x, base, w=28, h=96, wall=('B0', 'B1', 'B2', 'B3')):
    a = np.array(img); H, W = a.shape[:2]
    m = lancet_mask(H, W, x - w // 2, x + w // 2, base - h + int(w * 0.9), base)
    rim = lancet_mask(H, W, x - w // 2 - 3, x + w // 2 + 3, base - h + int(w * 0.9) - 1, base + 2)
    a[rim & ~m] = P[wall[3]]
    a[m] = P[wall[0]]
    img.paste(Image.fromarray(a))
    d = ImageDraw.Draw(img)
    d.rectangle([x - w // 2 - 5, base, x + w // 2 + 5, base + 3], fill=P[wall[2]])

def candelabra(img, x, base, h=44, arms=3):
    d = ImageDraw.Draw(img)
    d.polygon([(x - 7, base), (x + 7, base), (x + 2, base - 5), (x - 2, base - 5)], fill=P['Y0'])
    d.line([x, base - 5, x, base - h], fill=P['Y1'], width=2)
    for k in range(0, h - 8, 8): d.rectangle([x - 1, base - 10 - k, x + 2, base - 9 - k], fill=P['Y2'])
    top = base - h
    xs = [x] if arms == 1 else [x - 9, x, x + 9] if arms == 3 else [x - 14, x - 7, x, x + 7, x + 14]
    d.arc([x - 10, top - 6, x + 10, top + 6], 0, 180, fill=P['Y1'])
    if arms == 5: d.arc([x - 15, top - 9, x + 15, top + 9], 0, 180, fill=P['Y0'])
    lights = []
    for cx in xs:
        ty = top - (2 if cx == x else 0)
        d.rectangle([cx - 2, ty - 1, cx + 2, ty], fill=P['Y2'])
        d.rectangle([cx - 1, ty - 7, cx + 1, ty - 2], fill=P['W'])
        # wax drips
        d.point((cx + 1, ty - 3), fill=P['L'])
        d.point((cx, ty - 9), fill=P['O2']); d.point((cx, ty - 8), fill=P['O3'])
        d.point((cx, ty - 10), fill=P['O1'])
        lights.append((cx, ty - 9))
    return lights

def cobweb(d, x, y, r, flip=False):
    sgn = -1 if flip else 1
    for ang in (0, 30, 60, 90):
        a = math.radians(ang)
        d.line([x, y, x + sgn * int(r * math.cos(a)), y + int(r * math.sin(a))], fill=(160, 160, 170, 70))
    for k in range(3, r, 4):
        pts = [(x + sgn * int(k * math.cos(math.radians(t))), y + int(k * math.sin(math.radians(t))) + (1 if t in (15, 45, 75) else 0)) for t in range(0, 91, 15)]
        d.line(pts, fill=(160, 160, 170, 55))

def catenary(d, x0, x1, y, sag, col, lights=None, img=None, step=22):
    pts = []
    for xx in range(x0, x1 + 1):
        t = (xx - x0) / max(1, x1 - x0)
        pts.append((xx, y + int(sag * 4 * t * (1 - t))))
    d.line(pts, fill=col)
    out = []
    if lights:
        for xx in range(x0 + step // 2, x1, step):
            t = (xx - x0) / max(1, x1 - x0)
            yy = y + int(sag * 4 * t * (1 - t))
            out.append((xx, yy))
    return out

def paper_lantern(d, x, y, col=('O1', 'O2', 'O3')):
    d.line([x, y, x, y + 2], fill=P['D'])
    d.ellipse([x - 3, y + 2, x + 3, y + 10], fill=P[col[0]])
    d.ellipse([x - 2, y + 3, x + 2, y + 9], fill=P[col[1]])
    d.point((x, y + 6), fill=P[col[2]])
    d.line([x - 2, y + 2, x + 2, y + 2], fill=P['R1']); d.line([x - 2, y + 10, x + 2, y + 10], fill=P['R1'])

def pipe_h(d, x0, x1, y, r=4, cols=('M0', 'M1', 'M2', 'M3')):
    for k in range(-r, r + 1):
        t = (k + r) / (2 * r)
        c = cols[0] if t > 0.8 else cols[1] if t > 0.45 else cols[2] if t > 0.15 else cols[3]
        d.line([x0, y + k, x1, y + k], fill=P[c])
    for bx in range(x0 + 10, x1, 48):
        d.rectangle([bx, y - r - 1, bx + 4, y + r + 1], fill=P['M1']); d.point((bx + 2, y - r), fill=P['M4'])

def pipe_v(d, x, y0, y1, r=4, cols=('M0', 'M1', 'M2', 'M3')):
    for k in range(-r, r + 1):
        t = (k + r) / (2 * r)
        c = cols[3] if t < 0.2 else cols[2] if t < 0.5 else cols[1] if t < 0.85 else cols[0]
        d.line([x + k, y0, x + k, y1], fill=P[c])
    for by in range(y0 + 12, y1, 40):
        d.rectangle([x - r - 1, by, x + r + 1, by + 3], fill=P['M1']); d.point((x - r, by + 1), fill=P['M4'])

def drip(d, x, y0, y1, col=P['B4']):
    for y in range(y0, y1, 6): d.point((x, y), fill=col)
    d.point((x, y1), fill=P['B5'])

def dead_tree(d, x, base, h, seed, col):
    rng = np.random.default_rng(seed)
    def br(x0, y0, ang, ln, w, depth):
        x1 = x0 + ln * math.sin(ang); y1 = y0 - ln * math.cos(ang)
        d.line([x0, y0, x1, y1], fill=col, width=max(1, int(w)))
        if depth > 0:
            for da in (-0.45 - rng.random() * 0.3, 0.35 + rng.random() * 0.3):
                br(x1, y1, ang + da, ln * (0.62 + rng.random() * 0.15), w * 0.62, depth - 1)
    br(x, base, (rng.random() - 0.5) * 0.2, h * 0.38, max(2, h / 22), 5)

def grass(d, x0, x1, base, hmin, hmax, seed, cols):
    rng = np.random.default_rng(seed)
    for x in range(x0, x1):
        if rng.random() < 0.55:
            h = int(rng.integers(hmin, hmax)); lean = int(rng.integers(-3, 4))
            c = cols[int(rng.integers(0, len(cols)))]
            d.line([x, base, x + lean, base - h], fill=c)

def rim_light(img, col, side='top', amt=1):
    """Paint 1px rim on silhouette edges facing a direction."""
    a = np.array(img); op = a[..., 3] > 0
    e = np.zeros_like(op)
    if side in ('top', 'all'): e[1:, :] |= op[1:, :] & ~op[:-1, :]
    if side in ('left', 'all'): e[:, 1:] |= op[:, 1:] & ~op[:, :-1]
    if side in ('right', 'all'): e[:, :-1] |= op[:, :-1] & ~op[:, 1:]
    a[e] = col
    return Image.fromarray(a)

# ---------------------------------------------------------------- foreground silhouette kit

def fg_pillar(d, x, w, H, cap=True, base_h=26):
    d.rectangle([x, 0, x + w, H], fill=SIL)
    # fluting (slightly lighter lines)
    for fx in range(x + 4, x + w - 2, 6): d.line([fx, 0, fx, H], fill=SIL2)
    if cap:
        d.rectangle([x - 6, H - base_h, x + w + 6, H], fill=SIL)
        d.rectangle([x - 3, H - base_h - 6, x + w + 3, H - base_h], fill=SIL)

def fg_arch_top(img, x0, x1, depth):
    """Dark spandrel across the top: a pointed arch opening between x0..x1."""
    a = np.array(img); H, W = a.shape[:2]
    band = np.zeros((H, W), bool); band[:depth + (x1 - x0), max(0, x0 - 40):min(W, x1 + 40)] = True
    hole = lancet_mask(H, W, x0, x1, depth + int((x1 - x0) * 0.9), H)
    band[:depth, max(0, x0 - 40):min(W, x1 + 40)] = True
    m = band & ~hole
    a[m] = SIL
    img.paste(Image.fromarray(a))

def fg_balustrade(d, x0, x1, base, h=30):
    d.rectangle([x0, base - h, x1, base - h + 5], fill=SIL)
    d.rectangle([x0, base - 5, x1, base], fill=SIL)
    for bx in range(x0 + 4, x1 - 4, 10):
        d.ellipse([bx - 3, base - h + 8, bx + 3, base - h + 16], fill=SIL)
        d.rectangle([bx - 1, base - h + 5, bx + 1, base - 5], fill=SIL)
        d.ellipse([bx - 3, base - 16, bx + 3, base - 7], fill=SIL)

def fg_rubble(d, x0, x1, base, seed, hmax=18):
    rng = np.random.default_rng(seed)
    x = x0
    while x < x1:
        w = int(rng.integers(6, 22)); h = int(rng.integers(4, hmax))
        d.polygon([(x, base), (x + 2, base - h), (x + w - 3, base - h + int(rng.integers(0, 4))), (x + w, base)], fill=SIL)
        x += w - 2

def fg_chain_hook(d, x, y1):
    for y in range(0, y1):
        k = y % 6
        if k < 4: d.point((x - 1, y), fill=SIL); d.point((x + 1, y), fill=SIL)
        if k in (0, 3): d.point((x, y), fill=SIL)
    d.arc([x - 4, y1 - 2, x + 4, y1 + 8], 0, 200, fill=SIL, width=2)

# ---------------------------------------------------------------- areas

def lit(img, lights, r=26, col=None, s=0.35):
    for (x, y) in lights: img = glow(img, x, y, r, col or P['O1'], s)
    return img

def lantern_lights(img, xs, y_top, lengths, lit_=True, scale=1):
    d = ImageDraw.Draw(img); L = []
    for x, ln in zip(xs, lengths):
        chain(d, x, y_top, y_top + ln)
        b = lantern(img, x, y_top + ln, lit_, scale)
        L.append((x, y_top + ln + 9 * scale))
    return L

def area_temple_hall(W=640, H=360):
    near = canvas(W, H); d = ImageDraw.Draw(near)
    niche(near, 120, 300, 30, 110); statue(near, 120, 300, 72)
    niche(near, 520, 300, 30, 110); statue(near, 520, 300, 72, lit_left=False)
    banner(near, 225, 40, 26, 150, seed=1); banner(near, 415, 40, 26, 150, seed=2)
    L = lantern_lights(near, [40, 320, 600], 0, [110, 60, 110])
    L += candelabra(near, 180, 318, 46, 3); L += candelabra(near, 460, 318, 46, 3)
    cobweb(d, 0, 0, 22); cobweb(d, W - 1, 0, 22, flip=True)
    near = outline_soft(near)
    near = lit(near, L, 30, P['O1'], 0.28)
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    fg_pillar(d, -10, 44, H); fg_pillar(d, W - 34, 44, H)
    d.rectangle([0, 0, W, 8], fill=SIL)
    for cx, sg in ((34, 1), (W - 34, -1)):  # corner brackets springing from the pillars
        pts = [(cx, 8)] + [(cx + sg * int(70 * (1 - math.cos(t))), 8 + int(70 * math.sin(t) * 0.0) + int(46 * (1 - math.sin(t)))) for t in np.linspace(0, math.pi / 2, 12)]
        d.polygon([(cx, 8), (cx, 58)] + [(cx + sg * int(64 * math.sin(t)), 58 - int(50 * math.sin(t) ** 0.6)) for t in np.linspace(0, math.pi / 2, 14)] + [(cx + sg * 64, 8)], fill=SIL)
    fg_balustrade(d, 34, 200, H, 26); fg_rubble(d, 420, 600, H, 3, 14)
    fg_chain_hook(d, 300, 70)
    fg = rim_light(fg, RIM, 'left')
    return near, fg

def area_church(W=640, H=360):
    near = canvas(W, H); d = ImageDraw.Draw(near)
    censer(near, 320, 64); chain(d, 320, 0, 60)
    L = candelabra(near, 120, 300, 54, 5) + candelabra(near, 520, 300, 54, 5)
    near = outline_soft(near); near = lit(near, L, 34, P['O1'], 0.3)
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    # pew ends silhouettes
    for px in (14, 74, 520, 580):
        d.rectangle([px, H - 30, px + 44, H], fill=SIL)
        d.polygon([(px, H - 30), (px + 6, H - 42), (px + 12, H - 30)], fill=SIL)
        d.ellipse([px + 2, H - 44, px + 10, H - 36], fill=SIL)
    fg_pillar(d, -14, 30, H, cap=False)
    fg_pillar(d, W - 16, 30, H, cap=False)
    fg = rim_light(fg, RIMW, 'top')
    return near, fg

def area_church_court(W=640, H=360):
    near = canvas(W, H); d = ImageDraw.Draw(near)
    statue(near, 470, 312, 64, stone=('G', 'g', 'l', 'L'))
    # lamp posts
    L = []
    for x in (110, 330, 590):
        d.rectangle([x - 1, 210, x + 1, 312], fill=P['D']); d.rectangle([x - 4, 306, x + 4, 312], fill=P['G'])
        d.line([x, 214, x + 10, 214], fill=P['D']); lantern(near, x + 10, 214)
        L.append((x + 10, 223))
    banner(near, 220, 130, 18, 90, seed=4)
    # ivy strands
    rng = np.random.default_rng(5)
    for x in (0, 260, 400):
        for k in range(5):
            xx = x + k * 5; ln = int(rng.integers(30, 90))
            for y in range(0, ln):
                if rng.random() < 0.5: d.point((xx + int(2 * math.sin(y * 0.2 + k)), y), fill=P['B3'] if rng.random() < 0.6 else P['B4'])
    near = outline_soft(near); near = lit(near, L, 28, P['O1'], 0.3)
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    fg_pillar(d, -20, 40, H)
    grass(d, 0, W, H, 4, 22, 7, [SIL, SIL2])
    d.rectangle([W - 60, H - 70, W, H], fill=SIL)  # broken wall stub
    d.polygon([(W - 60, H - 70), (W - 44, H - 92), (W - 30, H - 78), (W, H - 100), (W, H - 70)], fill=SIL)
    grass(d, W - 60, W, H - 70, 3, 12, 8, [SIL2])
    fg = rim_light(fg, RIM, 'top')
    return near, fg

def area_cistern_halls(W=640, H=360):
    near = canvas(W, H); d = ImageDraw.Draw(near)
    pipe_h(d, 0, W, 48, 5); pipe_v(d, 150, 53, 300, 4); pipe_v(d, 470, 53, 250, 3)
    d.rectangle([462, 250, 478, 258], fill=P['M1']); d.rectangle([466, 258, 474, 262], fill=P['M0'])
    for x in (466, 470, 474): drip(d, x, 264, 330)
    for x in range(20, W, 37): drip(d, x, 56, 56 + (x * 7) % 60)
    # valve wheel
    d.ellipse([140, 120, 160, 140], outline=P['R2']); d.line([150, 120, 150, 140], fill=P['R1']); d.line([140, 130, 160, 130], fill=P['R1'])
    # hanging moss
    rng = np.random.default_rng(9)
    for x in range(0, W, 3):
        if rng.random() < 0.4:
            ln = int(rng.integers(3, 18)); d.line([x, 54, x, 54 + ln], fill=P['B3'] if rng.random() < 0.5 else P['B2'])
    L = lantern_lights(near, [300], 53, [40], True)
    near = outline_soft(near); near = lit(near, L, 30, P['O1'], 0.25)
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    fg_pillar(d, -6, 38, H); fg_pillar(d, W - 32, 38, H)
    d.rectangle([0, 0, W, 14], fill=SIL)
    for x in range(36, W - 30, 60): d.polygon([(x, 14), (x + 30, 14), (x + 15, 26)], fill=SIL)
    fg_rubble(d, 40, 160, H, 11, 12)
    # wet rim
    fg = rim_light(fg, hx('2b4a5e'), 'left')
    return near, fg

def area_lantern_village(W=640, H=360):
    near = canvas(W, H); d = ImageDraw.Draw(near)
    L = []
    for x0, x1, y, sag in ((0, 220, 110, 26), (220, 460, 100, 30), (460, 640, 112, 22)):
        d.rectangle([x0 - 1, y, x0 + 1, 312], fill=P['M0']) if x0 > 0 else None
        for (lx, ly) in catenary(d, x0, x1, y, sag, P['D'], True, step=24):
            paper_lantern(d, lx, ly); L.append((lx, ly + 6))
    d.rectangle([219, 100, 222, 312], fill=P['M1']); d.rectangle([459, 112, 462, 312], fill=P['M1'])
    # laundry / cloth line
    for (lx, ly) in catenary(d, 260, 420, 170, 12, P['g'], True, step=26):
        c = [P['R1'], P['B3'], P['M3'], P['W']][(lx // 26) % 4]
        d.rectangle([lx - 5, ly, lx + 5, ly + 14 + (lx % 7)], fill=c)
    # crates & barrels
    for bx in (80, 560):
        d.rectangle([bx, 290, bx + 22, 312], fill=P['M1']); d.rectangle([bx, 290, bx + 22, 292], fill=P['M3'])
        d.line([bx, 290, bx + 22, 312], fill=P['M0']); d.line([bx + 22, 290, bx, 312], fill=P['M0'])
    d.ellipse([110, 288, 128, 312], fill=P['M2']); d.line([110, 296, 128, 296], fill=P['G']); d.line([110, 305, 128, 305], fill=P['G'])
    near = outline_soft(near); near = lit(near, L, 18, P['O1'], 0.3)
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    grass(d, 0, 200, H, 4, 26, 12, [SIL, SIL2]); grass(d, 420, W, H, 3, 16, 13, [SIL, SIL2])
    # fence posts
    for x in range(0, 170, 24):
        d.rectangle([x, H - 44 - (x % 9), x + 5, H], fill=SIL); d.polygon([(x, H - 44 - (x % 9)), (x + 5, H - 44 - (x % 9)), (x + 2, H - 50 - (x % 9))], fill=SIL)
    d.line([0, H - 30, 170, H - 34], fill=SIL, width=3)
    # overhanging branch top-right
    dead_tree(d, W + 20, -10, 220, 3, SIL)
    fg = rim_light(fg, RIMW, 'top')
    return near, fg

def area_wasteland(W=640, H=360):
    near = canvas(W, H); d = ImageDraw.Draw(near)
    dead_tree(d, 90, 318, 160, 1, P['G']); dead_tree(d, 540, 318, 120, 2, P['G'])
    # toppled statue head + broken column
    d.rectangle([330, 270, 352, 318], fill=P['g']); d.polygon([(330, 270), (336, 262), (342, 268), (352, 258), (352, 270)], fill=P['g'])
    for y in range(274, 318, 6): d.line([332, y, 350, y], fill=P['G'])
    d.ellipse([380, 292, 412, 318], fill=P['g']); d.polygon([(384, 300), (396, 284), (408, 300)], fill=P['l'])
    d.rectangle([390, 302, 402, 312], fill=P['G'])
    # grave markers (no crosses: ring-topped steles)
    for x in (200, 228, 470):
        d.rectangle([x - 4, 296, x + 4, 318], fill=P['g']); d.ellipse([x - 6, 286, x + 6, 298], outline=P['l'], width=2)
    near = outline_soft(near); near = rim_light(near, P['l'], 'left')
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    grass(d, 0, W, H, 5, 34, 21, [SIL, SIL2])
    fg_rubble(d, 0, 120, H, 22, 22); fg_rubble(d, 520, 640, H, 23, 16)
    dead_tree(d, -20, H + 10, 300, 7, SIL)
    fg = rim_light(fg, RIM, 'top')
    return near, fg

def area_lower_galleries(W=640, H=360):
    near = canvas(W, H); d = ImageDraw.Draw(near)
    # hanging cages
    for x, ln in ((130, 90), (430, 60)):
        chain(d, x, 0, ln)
        d.rectangle([x - 9, ln, x + 9, ln + 30], outline=P['G'])
        for bx in range(x - 6, x + 9, 4): d.line([bx, ln, bx, ln + 30], fill=P['G'])
        d.polygon([(x - 9, ln), (x + 9, ln), (x, ln - 6)], fill=P['D'])
        d.point((x - 3, ln + 26), fill=P['W']); d.point((x + 2, ln + 27), fill=P['L'])
    gw = ('K', 'D', 'G', 'g'); gs = ('D', 'G', 'g', 'l')
    statue(near, 420, 318, 64, stone=gs)
    for x in (40, 600): niche(near, x, 290, 18, 50, wall=gw)
    cobweb(d, 0, 0, 30); cobweb(d, W - 1, 0, 30, flip=True); cobweb(d, 380, 240, 14); cobweb(d, 460, 240, 14, flip=True)
    L = candelabra(near, 40, 288, 18, 1) + candelabra(near, 600, 288, 18, 1)
    near = outline_soft(near); near = lit(near, L, 20, P['O1'], 0.3)
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    fg_pillar(d, 10, 34, H); d.polygon([(10, 60), (22, 40), (30, 58), (44, 30), (44, H), (10, H)], fill=SIL)
    d.rectangle([10, 0, 44, 30], fill=SIL)  # broken: gap
    fg_rubble(d, 0, 260, H, 31, 20); fg_rubble(d, 500, 640, H, 32, 14)
    fg_chain_hook(d, 560, 110)
    fg = rim_light(fg, RIM, 'right')
    return near, fg

def area_bell_tower(W=640, H=1080):
    near = canvas(W, H); d = ImageDraw.Draw(near)
    # bell ropes
    for x, y1 in ((200, 900), (420, 760), (520, 980)):
        for y in range(0, y1):
            d.point((x, y), fill=P['M2'] if (y // 3) % 2 else P['M3']); d.point((x + 1, y), fill=P['M1'])
        d.ellipse([x - 3, y1, x + 4, y1 + 10], fill=P['M2'])
    # small hanging bells
    for x, y in ((100, 300), (560, 520), (300, 700)):
        chain(d, x, y - 40, y)
        d.polygon([(x - 7, y + 14), (x - 5, y + 2), (x, y), (x + 5, y + 2), (x + 7, y + 14)], fill=P['Y1'])
        d.line([x - 7, y + 14, x + 7, y + 14], fill=P['Y3']); d.line([x - 4, y + 3, x - 5, y + 12], fill=P['Y2'])
    # cross-beams
    for y in (180, 480, 820):
        d.rectangle([0, y, W, y + 10], fill=P['M1']); d.line([0, y, W, y], fill=P['M3'])
        for x in range(0, W, 64): d.point((x + 6, y + 5), fill=P['M4'])
    near = outline_soft(near)
    fg = canvas(W, H); d = ImageDraw.Draw(fg)
    for y in (60, 400, 760):
        d.rectangle([0, y, 90, y + 18], fill=SIL); d.rectangle([W - 90, y, W, y + 18], fill=SIL)
        d.polygon([(0, y + 18), (0, y + 70), (52, y + 18)], fill=SIL); d.polygon([(W, y + 18), (W, y + 70), (W - 52, y + 18)], fill=SIL)
    d.rectangle([0, 0, 24, H], fill=SIL); d.rectangle([W - 24, 0, W, H], fill=SIL)
    # big gear silhouette
    gx, gy, gr = W - 20, 600, 70
    d.ellipse([gx - gr, gy - gr, gx + gr, gy + gr], fill=SIL)
    for k in range(16):
        a = k / 16 * math.tau
        d.rectangle([gx + (gr + 4) * math.cos(a) - 5, gy + (gr + 4) * math.sin(a) - 5, gx + (gr + 4) * math.cos(a) + 5, gy + (gr + 4) * math.sin(a) + 5], fill=SIL)
    d.ellipse([gx - 40, gy - 40, gx + 40, gy + 40], fill=(0, 0, 0, 0))
    for k in range(6):
        a = k / 6 * math.tau; d.line([gx, gy, gx + 42 * math.cos(a), gy + 42 * math.sin(a)], fill=SIL, width=6)
    fg = rim_light(fg, RIM, 'top')
    return near, fg

def outline_soft(img):
    """1px dark outline so decor reads against walls, but only where it borders empty space."""
    return outline(img, hx('0a0b10', 200))

AREAS = {
    'temple_hall': area_temple_hall, 'church': area_church, 'church_court': area_church_court,
    'cistern_halls': area_cistern_halls, 'lantern_village': area_lantern_village, 'wasteland': area_wasteland,
    'lower_galleries': area_lower_galleries, 'bell_tower': area_bell_tower,
}

if __name__ == '__main__':
    out = sys.argv[1]; names = sys.argv[2:] or list(AREAS)
    for n in names:
        near, fg = AREAS[n]()
        os.makedirs(f'{out}/backgrounds/{n}', exist_ok=True)
        near.save(f'{out}/backgrounds/{n}/near.png'); fg.save(f'{out}/backgrounds/{n}/fg.png')
        print(n)
