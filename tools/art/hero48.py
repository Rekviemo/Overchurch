"""Hand-authored 48px hero (style B, 640x360). Interior pixels only; outline is added automatically.
Body grid is drawn by hand; legs, sleeve and staff are drawn per frame so animation stays consistent."""
import json
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, outline

C = {'1': 'H4', '2': 'H3', '3': 'H2', '4': 'H1', '5': 'H0', 'D': 'D', 's': 'S2', 't': 'S3', 'u': 'S1',
     'r': 'R2', 'R': 'R3', 'q': 'R1', 'Q': 'R0', 'A': 'S1', 'B': 'Y0', 'c': 'Y3'}

BODY = [
    "........1112",
    "......112223",
    ".....1222333",
    "....12233333D",
    "...122333334DD",
    "..1223333334Dts",
    "..1233333334Dtst",
    "..12.3333334Dsss",
    ".....2333334Dssu",
    ".....1233334DDsu",
    "......qrRRrrrq4",
    ".....qqrrrrrrrq",
    ".....Qq1223334q",
    "....Qq12233333344",
    "....Q.1223333333344",
    "...Q..122333333334",
    "......122333333334",
    "......1223333333344",
    "......1223333333344",
    "......1223333333344",
    "......BBBBBBcBBBB",
    "......12233334334",
    "......122333343344",
    ".....1223333343344",
    ".....1223333343344",
    ".....1223333343344",
    ".....12233333433344",
    ".....12233333433344",
    "....122333334333344",
    "....122333334333344",
    "....1223333343333445",
    "....12233334..33445",
    "...1223333....33445",
    "...12.233.....3.45",
]
GW, GH = 24, 48          # grid
FW, FH = 72, 56          # frame cell
OX, OY = 22, FH - GH - 2  # grid offset inside frame; feet land on row FH-3 (pivot row FH-2 incl. outline)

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
    for i in range(9):                       # strap shoulder -> back hip
        x, y = 13 - i, 12 + round(i * 8 / 8)
        if cloak[y, x]: a[y, x] = PAL['Y0']
    a[21:27, 3:7] = PAL['S1']; a[21, 3:7] = PAL['S2']; a[21:27, 3] = PAL['Y0']; a[26, 3:7] = PAL['Y0']
    a[23, 5] = PAL['Y3']                     # buckle on the satchel
    # cloth folds: dithered shadow lines down the coat
    for fx, y0 in ((9, 22), (12, 24)):
        for y in range(y0, 33):
            if cloak[y, fx]: a[y, fx] = PAL['H1']
    return a

def leg(d, hip, foot, knee_fwd, col, boot):
    hx, hy = hip; fx, fy = foot
    kx, ky = (hx + fx) / 2 + knee_fwd, (hy + fy) / 2
    d.line([hx, hy, kx, ky], fill=PAL[col], width=2)
    d.line([kx, ky, fx, fy - 3], fill=PAL[col], width=2)
    d.rectangle([fx - 1, fy - 3, fx + 2, fy], fill=PAL[boot])
    d.point((fx + 3, fy), fill=PAL[boot]); d.point((fx, fy - 3), fill=PAL['G'])

def frame(front=0.0, back=0.0, lift_f=0, lift_b=0, bob=0, breathe=0, staff_dx=0, arm_dy=0, hem_flare=0,
          staff=None, lean=0, shift=0, flash=False, slash=None):
    """staff=None: walking-stick pose. staff=(deg, hdx, hdy): long end of the staff points at deg
    (0 = forward, 90 = up, 270 = down), hand offset from its rest spot. slash: (start_deg, end_deg) arc fx."""
    im = Image.new('RGBA', (FW, FH))
    d = ImageDraw.Draw(im)
    top = OY - bob
    ground = OY + GH - 1
    hipy = top + 31
    ox = OX + shift
    leg(d, (ox + 9, hipy), (ox + 9 + back, ground - lift_b), 1 + lift_b // 2, 'D', 'K')
    leg(d, (ox + 11, hipy), (ox + 11 + front, ground - lift_f), 1 + lift_f // 2, 'G', 'K')
    sx = ox + 20 + staff_dx
    hx_, hy = sx, top + 19 + arm_dy
    def draw_staff_free():
        ang = np.radians(staff[0]); dx, dy = np.cos(ang), -np.sin(ang)
        knob = (hx_ - 15 * dx, hy - 15 * dy); tip = (hx_ + 30 * dx, hy + 30 * dy)
        d.line([knob, tip], fill=PAL['Y1'], width=2)
        d.rectangle([knob[0] - 1, knob[1] - 1, knob[0] + 1, knob[1] + 1], fill=PAL['Y2'])
        d.point(tip, fill=PAL['Y3'])
    if staff is None:
        d.line([sx, top + 3, sx + staff_dx // 2, ground], fill=PAL['Y1'], width=2)
        d.line([sx, top + 3, sx, top + 4], fill=PAL['Y2'])
        d.rectangle([sx - 1, top + 2, sx + 2, top + 3], fill=PAL['Y2'])
    else:
        hx_, hy = ox + 18 + staff[1], top + 19 + staff[2]
    b = body_layer(breathe)
    if lean:
        b[0:22] = np.roll(b[0:22], lean, axis=1)
    if hem_flare:
        b[30:34] = np.roll(b[30:34], -hem_flare, axis=0)[:4]
    im.alpha_composite(Image.fromarray(b), (ox, top))
    if staff is not None:
        draw_staff_free()
    # sleeve + hand
    sh = (ox + 14 + lean, top + 14)
    d.line([sh, (hx_ - 2, hy)], fill=PAL['H1'], width=3)
    d.line([(sh[0], sh[1] - 1), (hx_ - 3, hy - 2)], fill=PAL['H3'], width=1)
    d.rectangle([hx_ - 1, hy - 1, hx_ + 1, hy + 1], fill=PAL['S2'])
    d.point((hx_ - 1, hy - 1), fill=PAL['S3'])
    im = outline(im)
    if slash:
        fx = Image.new('RGBA', (FW, FH)); fd = ImageDraw.Draw(fx)
        a0, a1 = slash
        for r, c in ((31, PAL['B5']), (29, PAL['W']), (27, PAL['B4'])):
            fd.arc([hx_ - r, hy - r, hx_ + r, hy + r], -a1, -a0, fill=c, width=1)
        im.alpha_composite(fx)
    if flash:
        a = np.array(im).astype(np.float32); m = a[..., 3] > 0
        a[m, :3] = a[m, :3] * 0.35 + np.array([214, 207, 194]) * 0.65
        im = Image.fromarray(a.astype(np.uint8))
    return im

# walk cycle: foot offsets (front, back), foot lift, body bob, staff sway
WALK = [(5, -5, 0, 0, 0), (3, -3, 0, 2, 0), (0, 0, 0, 4, 1), (-3, 3, 0, 2, 0),
        (-5, 5, 0, 0, 0), (-3, 3, 2, 0, 0), (0, 0, 4, 0, 1), (3, -3, 2, 0, 0)]

ANIMS = {
    'idle': ([frame(), frame(), frame(breathe=1), frame(breathe=1)], 4, True),
    'walk': ([frame(f, b, lf, lb, bob, staff_dx=(1 if f > 0 else 0), arm_dy=bob) for f, b, lf, lb, bob in WALK], 10, True),
    'jump': ([frame(3, -2, 6, 3, hem_flare=0, arm_dy=-2)], 1, False),
    'fall': ([frame(1, -2, 1, 0, hem_flare=1, arm_dy=-1)], 1, False),
    'land': ([frame(2, -3, 0, 0, bob=-1, breathe=1)], 1, False),
    'run': ([frame(f * 7 // 5, b * 7 // 5, lf + (2 if lf else 0), lb + (2 if lb else 0), bob, lean=1, staff=(235, -1, 1 + bob))
             for f, b, lf, lb, bob in WALK], 14, True),
    'attack': ([frame(1, -3, staff=(125, -3, -5), lean=-1),
                frame(5, -5, staff=(5, 3, -2), lean=1, slash=(5, 125)),
                frame(5, -5, staff=(-35, 3, 0), lean=1),
                frame(2, -3, staff=(60, 0, -1))], 16, False),
    'attack_up': ([frame(1, -2, staff=(200, 0, -2)),
                   frame(1, -2, staff=(88, 0, -8), slash=(30, 150)),
                   frame(1, -2, staff=(95, 0, -5))], 16, False),
    'attack_down': ([frame(3, -2, 6, 3, staff=(60, 0, -4)),
                     frame(3, -2, 6, 3, staff=(272, 0, 2), slash=(210, 330)),
                     frame(3, -2, 6, 3, staff=(268, 0, 1))], 16, False),
    'hurt': ([frame(-2, -6, shift=-2, lean=-1, staff=(110, -2, -3), flash=True),
              frame(-2, -6, shift=-2, lean=-1, staff=(110, -2, -3))], 10, False),
}

def sheet(png, js):
    names = list(ANIMS)
    cols = max(len(ANIMS[n][0]) for n in names)
    im = Image.new('RGBA', (cols * FW, len(names) * FH))
    meta = {'frame_w': FW, 'frame_h': FH, 'pivot': [OX + 11, FH - 2], 'facing': 'right',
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
