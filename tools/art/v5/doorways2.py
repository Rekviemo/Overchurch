"""Doorways v2: every door stands in a recessed stone portal set into the back wall of its own location.

* The opening is the door's own silhouette (props/church/door_closed.png arched, props/common/gate.png square),
  so each door type gets a frame of its own shape and sits exactly centred in it.
* Colours come from the location's background (far layer): six tones from its darkest to lightest stone, the
  frame one step lighter than the wall so it reads, the patch of bricks around it fades out with a ragged edge
  instead of a tall wall from nowhere.
* Village: one house design for every house; a door house, a gate house and the decorative house (painted door).
usage: py doorways2.py <assets/sprites>
"""
import os, sys, random
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import doorways as old   # village palette and helpers

DOORS = {'door': 'props/church/door_closed.png', 'gate': 'props/common/gate.png'}
LOCS = ['temple_hall', 'church_court', 'cistern_halls', 'copyists_quarter', 'lower_galleries', 'reading_rooms',
        'still_gardens', 'eternal_nave', 'the_exit', 'bell_tower']


def silhouette(path):
    a = np.array(Image.open(path).convert('RGBA'))[..., 3] > 0
    m = np.zeros_like(a)
    for y in range(a.shape[0]):
        xs = np.nonzero(a[y])[0]
        if len(xs): m[y, xs.min():xs.max() + 1] = True
    return m


def tones(area, out):
    im = np.array(Image.open(os.path.join(out, 'backgrounds', area, 'far.png')).convert('RGBA')).reshape(-1, 4)
    im = im[im[:, 3] > 0][:, :3].astype(float)
    lum = im @ [0.3, 0.59, 0.11]
    qs = np.percentile(lum, [3, 15, 35, 55, 75, 92, 99])
    T = []
    for i in range(6):
        sel = (lum >= qs[i]) & (lum <= qs[i + 1])
        T.append(im[sel].mean(0) if sel.any() else im.mean(0))
    T = np.array(T)
    # the frame is stone of this place but a little lighter so it reads against the wall
    lum = T @ [0.3, 0.59, 0.11]
    cap = np.minimum(1.0, 150.0 / np.maximum(lum[5], 1))       # very bright places (reading rooms) get toned down
    T = T * cap
    lift = np.clip(T * 1.22 + 6, 0, 255)
    return T.astype(np.uint8), lift.astype(np.uint8)


def portal(door_mask, T, L, seed=3, patch=11, band=6):
    dh, dw = door_mask.shape
    W = dw + 2 * (band + patch)
    top_pad = band + patch + 2
    H = dh + top_pad
    ox, oy = band + patch, top_pad
    op = np.zeros((H, W), bool); op[oy:oy + dh, ox:ox + dw] = door_mask
    ring = ndimage.binary_dilation(op, iterations=band) & ~op
    ring[H - 1:, :] = False
    out = np.zeros((H, W, 4), np.uint8)
    rnd = random.Random(seed)
    # --- brick patch with a ragged, fading border (only around the upper part and the sides)
    near = ndimage.binary_dilation(op | ring, iterations=patch)
    y = 0; row = 0
    while y < H:
        h = 5
        x = -(row % 2) * 6 - rnd.randint(0, 3)
        while x < W:
            w = rnd.choice((10, 12, 12, 14))
            x0, x1 = max(x, 0), min(x + w - 1, W)
            cy = min(y + h // 2, H - 1); cx = min((x0 + x1) // 2, W - 1)
            if x1 > x0 and y + h <= H and near[cy, cx] and rnd.random() > 0.12:
                d = ndimage.distance_transform_edt(~(op | ring))[cy, cx] if False else None
                c = rnd.choice((1, 2, 2, 3))
                out[y:y + h - 1, x0:x1 - 1, :3] = T[c]
                out[y:y + h - 1, x0:x1 - 1, 3] = 255
                out[y, x0:x1 - 1, :3] = T[min(c + 1, 5)]          # lit top edge
                out[y:y + h, x1 - 1:x1, :3] = T[0]; out[y:y + h, x1 - 1:x1, 3] = 255   # mortar
                out[y + h - 1, x0:x1, :3] = T[0]; out[y + h - 1, x0:x1, 3] = 255
            x += w
        y += h; row += 1
    # fade: bricks far from the frame get darker (they sink into the background wall)
    dist = ndimage.distance_transform_edt(~(op | ring))
    k = np.clip(1.0 - (dist - 3) / (patch + 2) * 0.55, 0.45, 1.0)
    out[..., :3] = (out[..., :3] * k[..., None]).astype(np.uint8)
    # --- frame: voussoir blocks following the opening, light from the top left
    cyc, cxc = oy + dw // 2, ox + dw // 2
    ang = np.degrees(np.arctan2(np.arange(H)[:, None] - cyc, np.arange(W)[None, :] - cxc))
    ys, xs = np.nonzero(ring)
    for y_, x_ in zip(ys, xs):
        if y_ < cyc:      # arch: blocks by angle
            blk = int((ang[y_, x_] + 180) // 14)
            joint = abs(((ang[y_, x_] + 180) % 14)) < 1.6
        else:             # jambs: blocks by height
            blk = (y_ - cyc) // 9 + 100
            joint = (y_ - cyc) % 9 == 0
        c = L[3] if blk % 2 else L[2]
        if joint: c = T[0]
        out[y_, x_, :3] = c; out[y_, x_, 3] = 255
    inner = ring & ndimage.binary_dilation(op, iterations=1)
    outer = ring & ~ndimage.binary_erosion(ring | op, iterations=1)
    for m, c in ((outer, T[0]), (inner, T[0])):
        out[m, :3] = c
    # highlight on the upper-left rim, shade on the right
    hl = ring & ~outer & ~inner & np.roll(outer, 1, 1) & (np.arange(H)[:, None] < oy + dh * 0.7)
    out[hl, :3] = L[5]
    sh = ring & ~outer & ~inner & np.roll(outer, -1, 1)
    out[sh, :3] = L[1]
    # keystone
    kx = cxc
    kt = oy - band
    out[kt:kt + band + 1, kx - 3:kx + 3, :3] = L[4]
    out[kt:kt + band + 1, kx - 3, :3] = T[0]; out[kt:kt + band + 1, kx + 2, :3] = T[0]
    out[kt, kx - 3:kx + 3, :3] = T[0]
    out[kt:kt + band + 1, kx - 3:kx + 3, 3] = 255
    # plinths at the foot of the jambs
    for x0 in (ox - band - 1, ox + dw):
        out[H - 9:H, x0:x0 + band + 1, :3] = L[3]; out[H - 9:H, x0:x0 + band + 1, 3] = 255
        out[H - 9, x0:x0 + band + 1, :3] = L[5]
        out[H - 9:H, x0, :3] = T[0]; out[H - 9:H, x0 + band, :3] = T[0]
    # recess behind the door: deep shadow, the door is drawn over it
    rec = ndimage.binary_dilation(op, iterations=1) & ~ring | op
    out[rec, :3] = (T[0] * 0.45).astype(np.uint8); out[rec, 3] = 255
    # threshold step
    out[H - 2:H, ox - band - 1:ox + dw + band + 1, :3] = L[2]; out[H - 2:H, ox - band - 1:ox + dw + band + 1, 3] = 255
    out[H - 2, ox - band - 1:ox + dw + band + 1, :3] = L[4]
    return Image.fromarray(out)


def village_house(kind, door_png):
    """The village house of doorways.py whose opening is exactly the door's silhouette."""
    im = old.village(silhouette(door_png))
    if kind == 'deco':      # decorative house: the same house with a closed door painted in
        d = Image.open(door_png).convert('RGBA')
        im.alpha_composite(d, ((im.width - d.width) // 2, im.height - d.height))
    return im


if __name__ == '__main__':
    out = sys.argv[1]
    dst = os.path.join(out, 'props', 'doorways'); os.makedirs(dst, exist_ok=True)
    masks = {k: silhouette(os.path.join(out, v)) for k, v in DOORS.items()}
    for loc in LOCS:
        T, L = tones(loc, out)
        for k, m in masks.items():
            portal(m, T, L, seed=sum(map(ord, loc + k))).save(os.path.join(dst, f'{loc}_{k}.png'))
    for k in ('door', 'gate'):
        village_house(k, os.path.join(out, DOORS[k])).save(os.path.join(dst, f'village_{k}.png'))
    village_house('deco', os.path.join(out, DOORS['door'])).save(os.path.join(out, 'props', 'lantern_village', 'house.png'))
    print('ok')
