"""Doorways for doors that stand in the middle of a room (room_entity._add_doorway).

temple: a stone portal (pilasters, pointed archivolt, tympanum with the three rings) plus a vertically tileable
        wall strip; the game stacks the strip up to the ceiling, so the door sits in a real wall, not in a block.
village: a whole little house (stone walls, timber frame, window, lantern, roof) whose door opening fits the
        40x64 door, in the palette of the village's house.png.
usage: py doorways.py <assets/sprites>
"""
import os, sys, random, math
from PIL import Image, ImageDraw

D = 40, 64          # door sprite size (props/church/door_closed.png)


def hexc(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


OUT = hexc('0d0c11')

# ---------------------------------------------------------------- temple ---------------------------------------
T = {k: hexc(v) for k, v in dict(mortar='0f1622', d='172233', m='23334a', l='35506b', h='56778f', hh='8aa6b8',
                                 rec='0b0f17', gold='7a6236', gold2='b08a4a').items()}


def bricks(im, box, seed, rows=(5, 6), ox=0):
    """Running-bond blue bricks inside box (x0,y0,x1,y1), lit from the top left."""
    rnd = random.Random(seed)
    dr = ImageDraw.Draw(im)
    x0, y0, x1, y1 = box
    dr.rectangle((x0, y0, x1 - 1, y1 - 1), fill=T['mortar'])
    y = y0
    row = 0
    while y < y1:
        h = rows[row % len(rows)]
        x = x0 - (ox + (row % 2) * 7) % 14
        while x < x1:
            w = 14
            c = rnd.choice(['d', 'm', 'm', 'm', 'l'])
            bx0, bx1 = max(x, x0), min(x + w - 1, x1)
            by1 = min(y + h - 1, y1)
            if bx1 - bx0 >= 1 and by1 - y >= 1:
                dr.rectangle((bx0, y, bx1 - 1, by1 - 1), fill=T[c])
                hl = {'d': 'm', 'm': 'l', 'l': 'h'}[c]
                dr.line((bx0, y, bx1 - 1, y), fill=T[hl])
                if bx0 == x:
                    dr.line((bx0, y, bx0, by1 - 1), fill=T[hl])
                if rnd.random() < 0.18:
                    dr.point((rnd.randint(bx0, bx1 - 1), rnd.randint(y, by1 - 1)), fill=T['d'])
            x += w
        y += h
        row += 1


def pilaster(im, x0, x1, y0, y1):
    dr = ImageDraw.Draw(im)
    dr.rectangle((x0, y0, x1 - 1, y1 - 1), fill=T['m'])
    dr.line((x0, y0, x0, y1 - 1), fill=T['h'])
    dr.line((x0 + 1, y0, x0 + 1, y1 - 1), fill=T['l'])
    dr.line((x1 - 2, y0, x1 - 2, y1 - 1), fill=T['d'])
    dr.line((x1 - 1, y0, x1 - 1, y1 - 1), fill=T['mortar'])
    # fluting
    for x in range(x0 + 4, x1 - 3, 3):
        dr.line((x, y0, x, y1 - 1), fill=T['d'])


def temple():
    W, H = 84, 118
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    bricks(im, (10, 0, W - 10, H), 7)
    cx = W // 2
    dx0, dx1 = cx - D[0] // 2, cx + D[0] // 2
    top = H - D[1]
    # pointed archivolt: three bands of voussoirs around the opening
    import math
    for band, col in ((9, 'd'), (7, 'h'), (5, 'l'), (3, 'm')):
        r = D[0] // 2 + band
        for y in range(top - r - 2, top + 1):
            for x in range(dx0 - band, dx1 + band):
                # two circles of radius r centred on the opposite jambs -> gothic arch
                ok = ((x - (dx1 + band - r)) ** 2 + (y - top) ** 2 <= r * r and
                      (x - (dx0 - band + r)) ** 2 + (y - top) ** 2 <= r * r)
                if ok:
                    im.putpixel((x, y), T[col])
    # tympanum (recess) above the door with the three rings
    r = D[0] // 2
    for y in range(top - r - 2, top + 1):
        for x in range(dx0, dx1):
            if ((x - (dx1 - r)) ** 2 + (y - top) ** 2 <= r * r and (x - (dx0 + r)) ** 2 + (y - top) ** 2 <= r * r):
                im.putpixel((x, y), T['rec'])
    for i, ox in enumerate((-5, 0, 5)):
        dr.ellipse((cx + ox - 3, top - 15, cx + ox + 3, top - 9), outline=T['gold'])
    dr.point((cx, top - 15), fill=T['gold2'])
    # jambs + door recess
    dr.rectangle((dx0 - 9, top, dx0 - 1, H - 1), fill=T['l'])
    dr.rectangle((dx1, top, dx1 + 8, H - 1), fill=T['d'])
    dr.line((dx0 - 9, top, dx0 - 9, H - 1), fill=T['hh'])
    dr.line((dx0 - 4, top, dx0 - 4, H - 1), fill=T['m'])
    dr.line((dx1 + 4, top, dx1 + 4, H - 1), fill=T['m'])
    dr.rectangle((dx0, top, dx1 - 1, H - 1), fill=T['rec'])
    # capitals at the spring of the arch
    for x in (dx0 - 10, dx1 - 1):
        dr.rectangle((x, top - 3, x + 10, top), fill=T['gold'])
        dr.line((x, top - 3, x + 10, top - 3), fill=T['gold2'])
    # pilasters at the edges, with bases
    pilaster(im, 0, 10, 0, H)
    pilaster(im, W - 10, W, 0, H)
    dr.rectangle((0, H - 6, W - 1, H - 1), fill=T['m'])
    dr.line((0, H - 6, W - 1, H - 6), fill=T['h'])
    dr.line((0, H - 1, W - 1, H - 1), fill=T['d'])
    dr.rectangle((dx0 - 2, H - 3, dx1 + 1, H - 1), fill=T['l'])     # threshold
    # dark outline on the outer edges
    dr.line((0, 0, 0, H - 1), fill=OUT)
    dr.line((W - 1, 0, W - 1, H - 1), fill=OUT)

    strip = Image.new('RGBA', (W, 33), (0, 0, 0, 0))   # 33 = 6+5+6+5+6+5: brick rows repeat seamlessly
    bricks(strip, (10, 0, W - 10, 33), 11, rows=(6, 5))
    pilaster(strip, 0, 10, 0, 33)
    pilaster(strip, W - 10, W, 0, 33)
    sd = ImageDraw.Draw(strip)
    sd.line((0, 0, 0, 32), fill=OUT)
    sd.line((W - 1, 0, W - 1, 32), fill=OUT)
    # a string course where the portal meets the strip
    dr.rectangle((0, 0, W - 1, 3), fill=T['l'])
    dr.line((0, 0, W - 1, 0), fill=T['hh'])
    dr.line((0, 3, W - 1, 3), fill=T['mortar'])
    return im, strip


# ---------------------------------------------------------------- village --------------------------------------
V = {k: hexc(v) for k, v in dict(mortar='2b2329', s0='3b3034', s1='4b3e40', s2='5e4f4e', s3='74625c', s4='8a7768',
                                 w0='2b241f', w1='3f352d', w2='564939', w3='6f5f4a', roof0='1c1a23', roof1='2e2c38',
                                 roof2='474452', roof3='5e5b6b', lit='f4c56a', lit2='e39a45', rec='0d0c11',
                                 arch0='2e2c38', arch1='474452').items()}


def village(door_mask=None):
    W, H = 104, 150
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    rnd = random.Random(5)
    wall_top = 40
    wx0, wx1 = 6, W - 6
    # stone walls, irregular warm bricks
    dr.rectangle((wx0, wall_top, wx1 - 1, H - 1), fill=V['mortar'])
    y, row = wall_top, 0
    while y < H:
        h = rnd.choice((5, 6, 6, 7))
        x = wx0 - rnd.randint(0, 9)
        while x < wx1:
            w = rnd.choice((9, 11, 12, 14))
            c = rnd.choice(('s1', 's2', 's2', 's2', 's3', 's3', 's4'))
            bx0, bx1 = max(x, wx0), min(x + w - 1, wx1)
            if bx1 - bx0 > 1:
                dr.rectangle((bx0, y, bx1 - 1, min(y + h - 2, H - 1)), fill=V[c])
                up = {'s1': 's2', 's2': 's3', 's3': 's4', 's4': 's4'}[c]
                dr.line((bx0, y, bx1 - 1, y), fill=V[up])
            x += w
        y += h
        row += 1
    # shade the wall under the eaves
    for yy in range(wall_top, wall_top + 6):
        for xx in range(wx0, wx1):
            p = im.getpixel((xx, yy))
            im.putpixel((xx, yy), tuple(int(v * 0.6) for v in p[:3]) + (255,))
    # timber frame: corner posts, a beam, braces
    for x in (wx0, wx1 - 6):
        dr.rectangle((x, wall_top, x + 5, H - 1), fill=V['w1'])
        dr.line((x, wall_top, x, H - 1), fill=V['w2'])
        dr.line((x + 5, wall_top, x + 5, H - 1), fill=V['w0'])
    by = H - 84
    dr.rectangle((wx0, by, wx1 - 1, by + 4), fill=V['w1'])
    dr.line((wx0, by, wx1 - 1, by), fill=V['w3'])
    dr.line((wx0, by + 4, wx1 - 1, by + 4), fill=V['w0'])
    for (x0, x1) in ((wx0 + 6, wx0 + 16), (wx1 - 7, wx1 - 17)):
        dr.line((x0, by + 5, x1, by + 15), fill=V['w1'], width=3)
        dr.line((x0, by + 5, x1, by + 15), fill=V['w2'], width=1)
    # door opening: round stone arch + dark recess, exactly the door size
    cx = W // 2
    dx0, dx1 = cx - D[0] // 2, cx + D[0] // 2
    top = H - D[1]
    if door_mask is None:
        for band, col in ((5, 'arch0'), (3, 'arch1')):
            r = D[0] // 2 + band
            dr.ellipse((cx - r, top - r + 8, cx + r - 1, top + r + 8), fill=V[col])
            dr.rectangle((dx0 - band, top + 8, dx1 + band - 1, H - 1), fill=V[col])
        r = D[0] // 2
        dr.ellipse((cx - r, top - r + 8, cx + r - 1, top + r + 8), fill=V['rec'])
        dr.rectangle((dx0, top + 8, dx1 - 1, H - 1), fill=V['rec'])
    else:   # opening = the door's own silhouette, with a ring of voussoirs of the same shape
        import numpy as np
        from scipy import ndimage
        dh, dw = door_mask.shape
        ox, oy = cx - dw // 2, H - dh
        dx0, dx1 = ox, ox + dw
        op = np.zeros((H, W), bool); op[oy:oy + dh, ox:ox + dw] = door_mask
        ring = ndimage.binary_dilation(op, iterations=4) & ~op
        cyc = oy + dw // 2
        px_ = im.load()
        for y_, x_ in zip(*np.nonzero(ring)):
            if y_ < cyc:
                ang = math.degrees(math.atan2(y_ - cyc, x_ - cx)) + 180
                joint = (ang % 16) < 2
            else:
                joint = (y_ - cyc) % 8 == 0
            px_[int(x_), int(y_)] = V['arch0'] if joint else V['arch1']
        outer = ring & ~ndimage.binary_erosion(ring | op, iterations=1)
        for y_, x_ in zip(*np.nonzero(outer | op)):
            px_[int(x_), int(y_)] = V['rec']
    dr.rectangle((dx0 - 4, H - 3, dx1 + 3, H - 1), fill=V['w3'])       # step
    dr.line((dx0 - 4, H - 3, dx1 + 3, H - 3), fill=V['s4'])
    # window with warm light and shutters, above the beam
    wy = wall_top + 10
    dr.rectangle((cx - 10, wy - 1, cx + 9, wy + 18), fill=V['w0'])
    dr.rectangle((cx - 8, wy + 1, cx + 7, wy + 16), fill=V['lit'])
    dr.rectangle((cx - 8, wy + 9, cx + 7, wy + 16), fill=V['lit2'])
    dr.line((cx, wy + 1, cx, wy + 16), fill=V['w0'])
    dr.line((cx - 8, wy + 8, cx + 7, wy + 8), fill=V['w0'])
    for sx in (cx - 17, cx + 10):
        dr.rectangle((sx, wy - 1, sx + 6, wy + 18), fill=V['w2'])
        for yy in range(wy + 1, wy + 18, 3):
            dr.line((sx + 1, yy, sx + 5, yy), fill=V['w1'])
    dr.rectangle((cx - 12, wy + 19, cx + 11, wy + 21), fill=V['w3'])   # sill
    # lantern on a bracket beside the door
    lx, ly = dx1 + 10, top + 4
    dr.line((lx - 4, ly - 6, lx + 2, ly - 6), fill=V['w0'])
    dr.line((lx, ly - 6, lx, ly - 3), fill=V['w0'])
    dr.rectangle((lx - 3, ly - 3, lx + 3, ly + 5), fill=V['w0'])
    dr.rectangle((lx - 2, ly - 2, lx + 2, ly + 4), fill=V['lit'])
    dr.point((lx, ly + 1), fill=hexc('fff2c4'))
    # roof: overhanging slate, pitched, with a ridge and a chimney
    dr.rectangle((70, 4, 79, 30), fill=V['s1'])
    dr.line((70, 4, 70, 30), fill=V['s3'])
    dr.rectangle((68, 2, 81, 5), fill=V['s0'])
    poly = [(0, wall_top + 2), (W // 2, 8), (W - 1, wall_top + 2)]
    dr.polygon(poly, fill=V['roof1'])
    for yy in range(12, wall_top + 2, 4):           # shingle rows
        half = int((yy - 8) / (wall_top + 2 - 8) * (W // 2))
        dr.line((W // 2 - half, yy, W // 2 + half, yy), fill=V['roof0'])
        for xx in range(W // 2 - half + (yy // 4 % 2) * 3, W // 2 + half, 6):
            dr.point((xx, yy - 1), fill=V['roof2'])
    dr.line((0, wall_top + 2, W // 2, 8), fill=V['roof3'])
    dr.line((W // 2, 8, W - 1, wall_top + 2), fill=V['roof0'])
    dr.rectangle((0, wall_top + 2, W - 1, wall_top + 4), fill=V['roof0'])
    # outline the silhouette
    a = im.getchannel('A').load()
    px = im.load()
    for y in range(H):
        for x in range(W):
            if a[x, y] and (x in (0, W - 1) or y == 0 or not a[x - 1, y] or not a[x + 1, y] or not a[x, y - 1]):
                px[x, y] = OUT
    return im


if __name__ == '__main__':
    out = sys.argv[1]
    print("superseded by doorways2.py"); sys.exit(0)
    im, strip = temple()
    im.save(os.path.join(out, 'props', 'common', 'doorway_temple.png'))
    strip.save(os.path.join(out, 'props', 'common', 'doorway_temple_wall.png'))
    village().save(os.path.join(out, 'props', 'lantern_village', 'doorway_village.png'))
    print('ok')
