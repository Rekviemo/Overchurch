"""Hero v5b: the hooded wanderer from Gemini pixel-art animation sheets with full cycles.

Sheets (art_src/concepts): px_hero_walk (8), px_hero_run (8), px_hero_attack (rows: swing 6, up 4, air-down 4),
px_hero_misc (rows: idle 4; jump, fall, land, hurt1, hurt2). Every pose is keyed, split, pixelized with one
shared palette and placed by its torso centre and feet so the cycles do not jitter.
usage: py hero_anim.py <assets/sprites>
"""
import os, sys, json
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from build5 import clean, write_sheet, CONC          # noqa: E402
from px import key, split, pixelize2, palette_from, outline, despeckle  # noqa: E402
from paint import flash                              # noqa: E402
from build_people import swoosh, unthread            # noqa: E402

BODY = 60   # hood-to-feet height of the standing hero in game pixels (as before)
SHEETS = [('px_hero_misc', 248), ('px_hero_walk', 203), ('px_hero_run', 203 * 0.97), ('px_hero_attack', 175)]


def rows_of(f):
    parts = split(key(Image.open(os.path.join(CONC, f + '.png'))))
    parts = [(p, (x, y)) for _, p, (x, y) in parts]
    parts.sort(key=lambda t: t[1][1] + t[0].height)
    rows, cur = [], []
    for p, xy in parts:
        bot = xy[1] + p.height
        if cur and bot - (cur[-1][1][1] + cur[-1][0].height) > 50:
            rows.append(cur); cur = []
        cur.append((p, xy))
    rows.append(cur)
    return [[p for p, _ in sorted(r, key=lambda t: t[1][0])] for r in rows]


def anchor(im):
    a = np.array(im); al = a[..., 3] > 0
    r, g = a[..., 0].astype(int), a[..., 1].astype(int)
    body = al & ~((r > 140) & (g > 110))          # ignore the light wooden staff
    h = im.height
    band = body[int(h * 0.12):int(h * 0.55)]
    ax = float(np.median(np.nonzero(band)[1])) if band.any() else im.width / 2
    ys = np.nonzero(body.any(1))[0]
    return ax, float(ys.max() if len(ys) else h - 1)


def dewhite(im):
    """Pale grey/white pixels are the keyed paper showing through: give them a neighbour's colour,
    or drop them on the silhouette edge (these were the white specks)."""
    a = np.array(im).astype(int); al = a[..., 3] > 0
    mn = a[..., :3].min(-1); mx = a[..., :3].max(-1)
    bad = al & (mn > 150) & (mx - mn < 40)
    for _ in range(3):
        ys, xs = np.nonzero(bad)
        if not len(ys): break
        for y, x in zip(ys, xs):
            nb = [(y + dy, x + dx) for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0))
                  if 0 <= y + dy < a.shape[0] and 0 <= x + dx < a.shape[1]]
            good = [(yy, xx) for yy, xx in nb if al[yy, xx] and not bad[yy, xx]]
            if len(good) < 2:
                a[y, x, 3] = 0; al[y, x] = False
            else:
                a[y, x] = a[good[0]]
            bad[y, x] = False
    # a pale rim on top of a dark shape (paper fringe over the hood): take the colour from below
    lum = a[..., :3].mean(-1)
    for _ in range(2):
        al = a[..., 3] > 0
        above = np.zeros_like(al); above[1:] = al[:-1]
        below_dark = np.zeros_like(al); below_dark[:-1] = (lum[1:] < 70) & al[1:]
        m = al & ~above & (lum > 110) & below_dark
        ys, xs = np.nonzero(m)
        a[ys, xs] = a[ys + 1, xs]
        lum = a[..., :3].mean(-1)
    return Image.fromarray(a.astype(np.uint8))


def build():
    raw = {f: rows_of(f) for f, _ in SHEETS}
    scales = {f: BODY / h for f, h in SHEETS}
    allp = [(p, scales[f]) for f in raw for row in raw[f] for p in row]
    pal = palette_from([p for p, _ in allp], np.mean([s for _, s in allp]), 20, contrast=1.05)

    def px(p, s):
        im = unthread(despeckle(clean(outline(dewhite(pixelize2(p, s, pal, ss=4, contrast=1.05)), k=0.2)), 1))
        return im, anchor(im)
    P = {f: [[px(p, scales[f]) for p in row] for row in raw[f]] for f in raw}
    for f in P: print(f, [len(r) for r in P[f]])
    FW, FH, PV = 112, 112, [44, 93]

    def b(pose, dx=0, dy=0):
        im, (ax, ay) = pose
        fr = Image.new('RGBA', (FW, FH), (0, 0, 0, 0))
        fr.alpha_composite(im, (int(round(PV[0] - ax + dx)), int(round(PV[1] - ay + dy))))
        return fr
    misc, walk, run, atk = P['px_hero_misc'], P['px_hero_walk'][0], P['px_hero_run'][0], P['px_hero_attack']
    idle = misc[0]; jump, fall, land, hurt1, hurt2 = misc[1][:5]
    sw, up, dn = atk[0], atk[1], atk[2]
    A = {}
    A['idle'] = ([b(p) for p in idle], 4, True)
    A['walk'] = ([b(walk[i]) for i in (1, 2, 3, 5, 6, 7)], 8, True)   # frames 0 and 4 hold the staff upright
    lift = [0, -1, -3, -1, 0, -1, -3, -1]
    A['run'] = ([b(p, dy=lift[i]) for i, p in enumerate(run)], 14, True)
    A['jump'] = ([b(jump, dy=-4)], 1, False)
    A['fall'] = ([b(fall, dy=-2)], 1, False)
    A['land'] = ([b(land)], 1, False)
    s3 = swoosh(b(sw[3]), PV[0] + 6, PV[1] - 30, 44, -70, 20)
    A['attack'] = ([b(sw[0]), b(sw[1]), b(sw[2]), s3, b(sw[4]), b(sw[4]), b(sw[5])], 14, False)
    u2 = swoosh(b(up[2]), PV[0] + 2, PV[1] - 56, 30, 200, 340)
    A['attack_up'] = ([b(up[0]), b(up[1]), u2, b(up[2]), b(up[3])], 14, False)
    d2 = swoosh(b(dn[2], dy=-6), PV[0] + 8, PV[1] - 14, 24, 30, 150)
    A['attack_down'] = ([b(dn[0], dy=-6), b(dn[1], dy=-6), d2, b(dn[3], dy=-4), b(dn[3], dy=-4)], 14, False)
    A['hurt'] = ([flash(b(hurt1, dx=-2)), b(hurt2, dx=-2)], 10, False)
    return A, FW, FH, PV


if __name__ == '__main__':
    out = sys.argv[1]
    A, FW, FH, PV = build()
    write_sheet(A, FW, FH, PV, os.path.join(out, 'hero', 'hero'))
