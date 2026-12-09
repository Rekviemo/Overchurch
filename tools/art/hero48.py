"""Hand-authored 48px hero (style B, 640x360). Interior pixels only; outline is added automatically.
Body grid is drawn by hand; legs, sleeve and staff are drawn per frame so animation stays consistent."""
import json
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, outline

C = {'1': 'H4', '2': 'H3', '3': 'H2', '4': 'H1', '5': 'H0', 'D': 'D', 's': 'S2', 't': 'S3', 'u': 'S1',
     'r': 'R2', 'R': 'R3', 'q': 'R1', 'Q': 'R0', 'A': 'S1', 'B': 'Y0', 'c': 'Y3'}

BODY = [
    "...........1111",
    ".........11222233",
    "........1222333333",
    ".......12233333333",
    "......122333333334",
    ".....1223333333344DD",
    "....12233333333344DDD",
    "...122333333333344DDtt",
    "..1223333333333344Dtss",
    ".11223333333333344Dsstt",
    "..1122333333333344Dssss",
    "....12333333333344DDsu",
    ".....1233333333344DDss",
    "......1233333334444Dsu",
    ".......qrrRRRRrrrrqq4",
    "......qqrRRrrrrrrrrqQ",
    ".....Qqqrrrrrrrrrrqq4",
    "....QqqQ123333333344",
    "....Qqq1223333333334",
    "...Qqq.12233333333344",
    "...Qq..122333333333444",
    "..BBAA.1223333333334444",
    ".BAAAAA1223333333334444",
    ".BAAAAA122333333333344",
    ".BAAcAA12233333333334",
    ".BAAAAA122333333333344",
    "..BBBBB1223333333333344",
    ".....122333334333333344",
    ".....122333334333333344",
    "....1223333343333333344",
    "....12233333433333333344",
    "...122333333433333333344",
    "...122333334333333333445",
    "..1223333343333333333445",
    "..12233333433333333334455",
    ".1223.33.333.3333.3445",
]
GW, GH = 28, 48          # grid
FW, FH = 40, 56          # frame cell
OX, OY = 6, FH - GH - 2  # grid offset inside frame; feet land on row FH-3 (pivot row FH-2 incl. outline)

def body_layer(breathe=0):
    a = np.zeros((GH, GW, 4), np.uint8)
    for y, row in enumerate(BODY):
        for x, ch in enumerate(row):
            if ch in C:
                a[y, x] = PAL[C[ch]]
    if breathe:  # hood and shoulders sink 1px
        a[1:15] = a[0:14].copy(); a[0] = 0
    # satchel strap across chest (only over cloak pixels)
    cloak = np.isin(a[..., :3].reshape(-1, 3).view([('', np.uint8)] * 3).ravel(),
                    np.array([PAL[k][:3] for k in ('H4', 'H3', 'H2', 'H1')], np.uint8).view([('', np.uint8)] * 3).ravel()).reshape(GH, GW)
    for i in range(13):
        x, y = 5 + i, 21 - round(i * 6 / 12)
        if cloak[y, x]:
            a[y, x] = PAL['Y0']
    return a

def leg(d, hip, foot, knee_fwd, col, boot):
    hx, hy = hip; fx, fy = foot
    kx, ky = (hx + fx) / 2 + knee_fwd, (hy + fy) / 2
    d.line([hx, hy, kx, ky], fill=PAL[col], width=3)
    d.line([kx, ky, fx, fy - 2], fill=PAL[col], width=3)
    d.rectangle([fx - 1, fy - 2, fx + 3, fy], fill=PAL[boot])
    d.point((fx + 3, fy - 2), fill=PAL['D'])

def frame(front=0.0, back=0.0, lift_f=0, lift_b=0, bob=0, breathe=0, staff_dx=0, arm_dy=0, hem_flare=0):
    im = Image.new('RGBA', (FW, FH))
    d = ImageDraw.Draw(im)
    top = OY - bob
    ground = OY + GH - 1
    hipy = top + 35
    # back leg, then (body), then front leg so the cloak hem overlaps both thighs
    leg(d, (OX + 9, hipy), (OX + 9 + back, ground - lift_b), 1 + lift_b // 2, 'H0', 'K')
    leg(d, (OX + 13, hipy), (OX + 13 + front, ground - lift_f), 1 + lift_f // 2, 'D', 'K')
    # staff (behind hand, in front of body)
    sx = OX + 24 + staff_dx
    d.line([sx, top + 3, sx + staff_dx // 2, ground], fill=PAL['Y1'], width=2)
    d.line([sx, top + 3, sx, top + 4], fill=PAL['Y2'])
    d.rectangle([sx - 1, top + 2, sx + 2, top + 3], fill=PAL['Y2'])  # worn knob
    b = Image.fromarray(body_layer(breathe))
    if hem_flare:
        ba = np.array(b); ba[33:36] = np.roll(ba[33:36], -hem_flare, axis=0)[:3]; b = Image.fromarray(ba)
    im.alpha_composite(b, (OX, top))
    # sleeve + hand on the staff
    hy = top + 21 + arm_dy
    d.line([OX + 17, top + 18, sx - 2, hy], fill=PAL['H1'], width=4)
    d.line([OX + 17, top + 17, sx - 3, hy - 2], fill=PAL['H3'], width=1)
    d.rectangle([sx - 1, hy - 1, sx + 1, hy + 1], fill=PAL['S2'])
    d.point((sx - 1, hy - 1), fill=PAL['S3'])
    return outline(im)

# walk cycle: foot offsets (front, back), foot lift, body bob, staff sway
WALK = [(5, -5, 0, 0, 0), (3, -3, 0, 2, 0), (0, 0, 0, 4, 1), (-3, 3, 0, 2, 0),
        (-5, 5, 0, 0, 0), (-3, 3, 2, 0, 0), (0, 0, 4, 0, 1), (3, -3, 2, 0, 0)]

ANIMS = {
    'idle': ([frame(), frame(), frame(breathe=1), frame(breathe=1)], 4, True),
    'walk': ([frame(f, b, lf, lb, bob, staff_dx=(1 if f > 0 else 0), arm_dy=bob) for f, b, lf, lb, bob in WALK], 10, True),
    'jump': ([frame(3, -2, 6, 3, hem_flare=0, arm_dy=-2)], 1, False),
    'fall': ([frame(1, -2, 1, 0, hem_flare=1, arm_dy=-1)], 1, False),
    'land': ([frame(2, -3, 0, 0, bob=-1, breathe=1)], 1, False),
}

def sheet(png, js):
    names = list(ANIMS)
    cols = max(len(ANIMS[n][0]) for n in names)
    im = Image.new('RGBA', (cols * FW, len(names) * FH))
    meta = {'frame_w': FW, 'frame_h': FH, 'pivot': [OX + 13, FH - 2], 'facing': 'right',
            'note': 'pivot = point between the feet on the ground', 'animations': {}}
    for r, n in enumerate(names):
        frames, fps, loop = ANIMS[n]
        for c, f in enumerate(frames):
            im.alpha_composite(f, (c * FW, r * FH))
        meta['animations'][n] = {'row': r, 'frames': len(frames), 'fps': fps, 'loop': loop}
    im.save(png)
    json.dump(meta, open(js, 'w'), indent=2, ensure_ascii=False)
    return im

if __name__ == '__main__':
    import sys
    out = sys.argv[1] if len(sys.argv) > 1 else '.'
    im = sheet(f'{out}/hero.png', f'{out}/hero.json')
    bg = Image.new('RGBA', im.size, PAL['B3']); bg.alpha_composite(im)
    bg.resize((im.width * 5, im.height * 5), Image.NEAREST).save(f'{out}/hero_preview.png')
