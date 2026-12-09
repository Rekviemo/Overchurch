import sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, hero, glow, outline

rng = np.random.default_rng(7)

def lancet_mask(H, W, x0, x1, spring, base):
    """Equilateral pointed (gothic) arch opening between x0..x1, sides from base up to spring."""
    yy, xx = np.mgrid[0:H, 0:W]
    w = x1 - x0
    body = (xx >= x0) & (xx <= x1) & (yy >= spring) & (yy <= base)
    d0 = (xx - x0) ** 2 + (yy - spring) ** 2
    d1 = (xx - x1) ** 2 + (yy - spring) ** 2
    top = (yy < spring) & (d0 <= w * w) & (d1 <= w * w) & (xx >= x0) & (xx <= x1)
    return body | top

def paint(a, mask, col):
    a[mask] = col

def vgrad(a, y0, y1, cols, dither=True):
    n = len(cols)
    for y in range(y0, y1):
        t = (y - y0) / max(1, (y1 - y0)) * (n - 1)
        i = int(t); f = t - i
        for x in range(a.shape[1]):
            c = cols[min(i + (1 if dither and f > 0.5 and (x + y) % 2 == 0 else 0), n - 1)] if f <= 0.75 else cols[min(i + 1, n - 1)]
            a[y, x] = c

def arcade(a, H, W, base, height, bay, col, inner, u, colw=0.22, offset=0):
    """Row of colossal pointed arches: wall colour col, openings show what is behind (inner=None keeps)."""
    top = base - height
    wall = np.zeros((H, W), bool)
    wall[max(0, top - int(6 * u)):base, :] = True
    holes = np.zeros((H, W), bool)
    x = -bay + offset
    cw = int(bay * colw)
    while x < W + bay:
        x0, x1 = x + cw // 2, x + bay - cw // 2
        holes |= lancet_mask(H, W, x0, x1, top + int((x1 - x0) * 0.9), base)
        x += bay
    m = wall & ~holes
    paint(a, m, col)
    return m

def scene(W, H, hero_h, title=''):
    u = W / 320.0
    a = np.zeros((H, W, 4), np.uint8)
    # 1. void / far air
    vgrad(a, 0, H, [PAL['B0'], PAL['B1'], PAL['B2'], PAL['B3'], PAL['B2']])
    # distant towers / settlements built into architecture, warm windows
    for i in range(14):
        tx = int(rng.uniform(0, W)); tw = int(rng.uniform(4, 10) * u)
        tt = int(H * rng.uniform(0.28, 0.5))
        paint(a, (np.mgrid[0:H, 0:W][1] >= tx) & (np.mgrid[0:H, 0:W][1] < tx + tw) & (np.mgrid[0:H, 0:W][0] >= tt) & (np.mgrid[0:H, 0:W][0] < int(H * 0.72)), PAL['B3'])
        img = Image.fromarray(a); d = ImageDraw.Draw(img)
        d.polygon([(tx - 1, tt), (tx + tw, tt), (tx + tw // 2, tt - int(tw * 1.6))], fill=PAL['B3'])
        for k in range(int(rng.integers(1, 5))):
            wy = int(rng.uniform(tt + 3 * u, H * 0.68)); wx = tx + int(rng.uniform(1, max(2, tw - 2)))
            d.point((wx, wy), fill=PAL['O2'])
        a = np.array(img)
    # 2. far arcade (very large, foggy)
    arcade(a, H, W, int(H * 0.78), int(H * 0.52), int(70 * u), PAL['B3'], None, u, offset=int(20 * u))
    # string course + upper tier (triforium) to sell the scale
    a[int(H * 0.2):int(H * 0.2) + max(1, int(2 * u)), :] = PAL['B4']
    arcade(a, H, W, int(H * 0.2), int(H * 0.12), int(14 * u), PAL['B2'], None, u, colw=0.3)
    a[int(H * 0.06):int(H * 0.06) + max(1, int(u)), :] = PAL['B3']
    # 3. mid: huge lancet window with stained glass in the centre
    img = Image.fromarray(a)
    a = np.array(img)
    wx0, wx1 = int(W * 0.52), int(W * 0.74)
    wtop, wbase = int(H * 0.08), int(H * 0.62)
    frame = lancet_mask(H, W, wx0 - int(4 * u), wx1 + int(4 * u), wtop + int((wx1 - wx0) * 0.9), wbase + int(4 * u))
    glass = lancet_mask(H, W, wx0, wx1, wtop + int((wx1 - wx0) * 0.9), wbase)
    paint(a, frame, PAL['B1'])
    yy, xx = np.mgrid[0:H, 0:W]
    cell = int(5 * u)
    gcx, gcy = (wx0 + wx1) / 2, wtop + (wx1 - wx0) * 0.75
    r = np.sqrt((xx - gcx) ** 2 + (yy - gcy) ** 2) / u
    ang = (np.arctan2(yy - gcy, xx - gcx) + np.pi) / (2 * np.pi)
    rose = glass & (r < (wx1 - wx0) / u * 0.42)
    ring = (r // 4).astype(int)
    petal = (ang * 12).astype(int)
    rcols = [PAL['O2'], PAL['Y3'], PAL['R3'], PAL['B5'], PAL['R2'], PAL['Y2']]
    ridx = (ring + petal * (ring > 1)) % len(rcols)
    for i, c in enumerate(rcols):
        paint(a, rose & (ridx == i), c)
    paint(a, rose & ((r % 4) < 0.9), PAL['B1'])
    paint(a, rose & ((ang * 12) % 1 < 0.08) & (ring > 1), PAL['B1'])
    lower = glass & ~rose
    pan = ((xx - wx0) // cell) % 2
    band = (yy // (cell * 2)) % 3
    lcols = [PAL['B4'], PAL['R2'], PAL['B3'], PAL['Y2'], PAL['B5'], PAL['R3']]
    lidx = (pan * 3 + band) % len(lcols)
    for i, c in enumerate(lcols):
        paint(a, lower & (lidx == i), c)
    paint(a, lower & (yy % (cell * 2) == 0), PAL['B1'])
    paint(a, rose & (r < 3), PAL['O3'])
    cell = 10 ** 6
    lead = glass & (((xx - wx0) % cell == 0) | ((yy) % cell == 0))
    paint(a, lead, PAL['B1'])
    mull = glass & (np.abs(xx - (wx0 + wx1) // 2) <= max(0, int(u) - 1))
    paint(a, mull, PAL['B1'])
    # light shafts from window (banded translucent warm diagonals)
    img = Image.fromarray(a)
    shaft = canvas(W, H)
    sd = ImageDraw.Draw(shaft)
    for i, (k, al) in enumerate([(0, 46), (int(8 * u), 30), (int(16 * u), 22)]):
        sd.polygon([(wx0 + k, wtop + int(30 * u)), (wx1 - k, wtop + int(30 * u)),
                    (wx1 - k - int(60 * u), H), (wx0 + k - int(110 * u), H)], fill=PAL['O2'][:3] + (al,))
    img.alpha_composite(shaft)
    a = np.array(img)
    # 4. mid columns (dark, closer)
    for cxp in (0.12, 0.92):
        cx = int(W * cxp); cw = int(22 * u)
        paint(a, (xx >= cx - cw // 2) & (xx <= cx + cw // 2), PAL['B1'])
        paint(a, (xx >= cx - cw // 2) & (xx <= cx - cw // 2 + max(1, int(2 * u))), PAL['B2'])
        for fl in range(-cw // 2 + int(5 * u), cw // 2, int(5 * u)):
            paint(a, (xx == cx + fl), PAL['B0'])
    # 5. foreground balcony / bridge
    fy = int(H * 0.8)
    paint(a, yy >= fy, PAL['G'])
    paint(a, (yy >= fy) & (yy < fy + max(1, int(u))), PAL['l'])
    paint(a, (yy >= fy + int(2 * u)) & (yy < fy + int(3 * u)), PAL['D'])
    brick = int(16 * u)
    for r in range(4):
        y0 = fy + int(3 * u) + r * int(6 * u)
        paint(a, (yy == y0), PAL['D'])
        paint(a, (yy > y0) & (yy < y0 + int(6 * u)) & (((xx + (r % 2) * brick // 2) % brick) == 0), PAL['D'])
        paint(a, (yy == y0 + 1) & (((xx + (r % 2) * brick // 2) % brick) > 1), PAL['g'])
    # balustrade
    by = fy - int(12 * u)
    paint(a, (yy >= by) & (yy < by + max(2, int(2 * u))) & (xx > W * 0.38), PAL['g'])
    paint(a, (yy == by) & (xx > W * 0.38), PAL['L'])
    for bx in range(int(W * 0.4), W, int(7 * u)):
        m = (xx >= bx) & (xx < bx + max(2, int(3 * u))) & (yy > by) & (yy < fy)
        paint(a, m, PAL['G'])
        paint(a, m & (xx == bx), PAL['g'])
    img = Image.fromarray(a)
    # candle stand
    d = ImageDraw.Draw(img)
    cx, cy = int(W * 0.22), fy
    d.rectangle([cx - int(1 * u), cy - int(20 * u), cx, cy], fill=PAL['Y0'])
    d.rectangle([cx - int(4 * u), cy - int(21 * u), cx + int(3 * u), cy - int(20 * u)], fill=PAL['Y1'])
    for k in (-3, 0, 2):
        x = cx + int(k * u)
        d.rectangle([x, cy - int(25 * u), x + max(0, int(u) - 1), cy - int(21 * u)], fill=PAL['W'])
        d.rectangle([x, cy - int(27 * u), x + max(0, int(u) - 1), cy - int(26 * u)], fill=PAL['O3'])
    img = glow(img, cx, cy - int(26 * u), int(36 * u), PAL['O1'], 0.5)
    # hero
    hz = hero(hero_h)
    img.alpha_composite(hz, (int(W * 0.3), fy - hero_h + 1))
    # 6. dust motes in the light
    a = np.array(img)
    for i in range(int(60 * u)):
        x = int(rng.uniform(W * 0.25, W * 0.8)); y = int(rng.uniform(H * 0.2, fy))
        if a[y, x, 0] > 90:
            a[y, x] = PAL['O3']
    return Image.fromarray(a)

if __name__ == '__main__':
    W, H, hh, sc, out = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
    im = scene(W, H, hh)
    im.save(out.replace('.png', '_native.png'))
    im.resize((W * sc, H * sc), Image.NEAREST).save(out)
