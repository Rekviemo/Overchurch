"""Prologue NPCs (style B): old keeper of the small church, Tessa the lantern-mender.
Hand-authored grids (interior only, outline added automatically), facing right."""
import json, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, outline

def grid(rows, cmap, w, h):
    a = np.zeros((h, w, 4), np.uint8)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in cmap:
                a[y, x] = PAL[cmap[ch]]
    return a

# ---------------- keeper: stooped old man, grey-blue habit, faded gold cord, white beard
KC = {'1': 'B4', '2': 'B3', '3': 'B2', '4': 'B1', '5': 'B0', 't': 'S3', 's': 'S2', 'u': 'S1', 'D': 'K',
      'W': 'W', 'L': 'L', 'y': 'Y2', 'Y': 'Y1', 'b': 'M1'}
KEEPER = [
    "..........LLLL",
    ".........LttttL",
    "........Lttttttt",
    "........Ltttttsts",
    "........LtttsDDts",
    "........WLtttssstt",
    "........WWLtsssssu",
    ".........WWWWWsss",
    ".........WWWWWWWs",
    "........2WWWWWWWW",
    ".......122WWWWWW",
    "......1223WWWWW3",
    ".....12233WWWW333",
    "....1223333WW33334",
    "....12233333333334",
    "...122333333333334ss",
    "...1223333333333344ts",
    "...122333333333334.uss",
    "...yyyyyyyyyyyyyyy",
    "...122Y33333333334",
    "...122Y333333333344",
    "..1223Y333333333344",
    "..1223Y333333333344",
    "..12233Y33333333344",
    "..12233Y333333333344",
    "..12233y333333333344",
    "..1223333333333333344",
    "..1223333333333333344",
    ".12233333333333333344",
    ".12233333333333333344",
    ".122333333333333333444",
    ".122333333333333333444",
    ".1223333333333333333444",
    ".1223333333333333333444",
    "12233333333333333333444",
    "12233333333333333333444",
    "12233333333333333333445",
    "4444444444444444444455",
    "...bbbb.......bbbbb",
]

# ---------------- Tessa: young woman, auburn hair tied back, rolled sleeves, leather apron, small lantern
TC = {'h': 'R1', 'H': 'R2', 'k': 'R0', 't': 'S3', 's': 'S2', 'u': 'S1', 'D': 'K', 'w': 'W', 'l': 'L',
      'v': 'B3', 'V': 'B2', 'x': 'B1', 'a': 'M2', 'A': 'M3', 'n': 'M1', 'y': 'Y2', 'Y': 'Y1', 'o': 'O2', 'O': 'O3', 'g': 'G'}
TESSA = [
    ".......hhhh",
    ".....hHHHHhh",
    "....hHHhhhhhh",
    "...hhHhhhhttt",
    "..khhhhhhtttts",
    ".kkhhhhhhttDts",
    "..k.hhhhhtttss",
    ".....hhhhttssu",
    "......hhhtsss",
    ".......ssss",
    "......vwwwwv",
    ".....vwwlwwwv",
    "....vvVwwwwwVv",
    "...vvVVwwwwVVvt",
    "...vVVaaaaaaVVst",
    "...vVVaAAAAaaVss",
    "...tsVaAAAAAaVx.",
    "...tsVaAyAAAaVx.",
    "...ssxaAAAAAaVx",
    "....sxaAAnAAax",
    ".....xaAAnAAax",
    ".....xaAAAAAax",
    ".....xaAAAAAaa",
    "......aaAAAaa",
]

def keeper_frame(breathe=0, nod=0):
    W, H = 32, 48
    a = grid(KEEPER, KC, 24, len(KEEPER))
    if breathe: a[1:18] = a[0:17].copy(); a[0] = 0
    if nod:  # head tilts down 1px (talking)
        a[1:10, 8:20] = a[0:9, 8:20].copy(); a[0, 8:20] = 0
    im = Image.new('RGBA', (W, H))
    im.alpha_composite(Image.fromarray(a), (4, H - len(KEEPER) - 2))
    return outline(im)

def tessa_frame(front=0, back=0, bob=0, breathe=0, nod=0, lift_f=0, lift_b=0, flicker=0):
    W, H = 32, 48
    im = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(im)
    top = H - 2 - 42 - bob
    ground = H - 3
    hipy = top + len(TESSA) - 1
    for hx, off, lift, col in ((9, back, lift_b, 'M0'), (12, front, lift_f, 'G')):
        fx = hx + off
        kx = (hx + fx) / 2 + 1 + lift // 2
        d.line([hx, hipy, kx, (hipy + ground) / 2], fill=PAL[col], width=3)
        d.line([kx, (hipy + ground) / 2, fx, ground - 2 - lift], fill=PAL[col], width=3)
        d.rectangle([fx - 1, ground - 2 - lift, fx + 3, ground - lift], fill=PAL['D'])
    a = grid(TESSA, TC, 20, len(TESSA))
    if breathe: a[1:10] = a[0:9].copy(); a[0] = 0
    if nod: a[1:10, 4:16] = a[0:9, 4:16].copy(); a[0, 4:16] = 0
    im.alpha_composite(Image.fromarray(a), (3, top))
    # small lantern hanging from the front hand
    lx, ly = 3 + 4, top + 19
    d.line([lx, ly, lx, ly + 3], fill=PAL['l'])
    d.rectangle([lx - 2, ly + 3, lx + 2, ly + 9], fill=PAL['Y1'])
    d.rectangle([lx - 1, ly + 4, lx + 1, ly + 8], fill=PAL['O3'] if flicker else PAL['O2'])
    d.line([lx - 2, ly + 3, lx + 2, ly + 3], fill=PAL['Y2'])
    return outline(im)

TWALK = [(4, -4, 0, 0, 0), (2, -2, 0, 2, 0), (0, 0, 0, 3, 1), (-2, 2, 0, 2, 0),
         (-4, 4, 0, 0, 0), (-2, 2, 2, 0, 0), (0, 0, 3, 0, 1), (2, -2, 2, 0, 0)]

SHEETS = {
    'keeper': ({'idle': ([keeper_frame(), keeper_frame(), keeper_frame(1), keeper_frame(1)], 3, True),
                'talk': ([keeper_frame(), keeper_frame(nod=1)], 4, True)}, [16, 46]),
    'tessa': ({'idle': ([tessa_frame(flicker=0), tessa_frame(flicker=1), tessa_frame(breathe=1), tessa_frame(breathe=1, flicker=1)], 4, True),
               'talk': ([tessa_frame(), tessa_frame(nod=1, flicker=1)], 4, True),
               'walk': ([tessa_frame(f, b, bob, lift_f=lf, lift_b=lb, flicker=i % 2) for i, (f, b, lf, lb, bob) in enumerate(TWALK)], 10, True)},
              [12, 46]),
}

def build(out):
    import os
    for name, (anims, pivot) in SHEETS.items():
        os.makedirs(f'{out}/npc/{name}', exist_ok=True)
        cols = max(len(f) for f, _, _ in anims.values())
        im = Image.new('RGBA', (cols * 32, len(anims) * 48))
        meta = {'frame_w': 32, 'frame_h': 48, 'pivot': pivot, 'facing': 'right', 'animations': {}}
        for r, (an, (frames, fps, loop)) in enumerate(anims.items()):
            for c, f in enumerate(frames): im.alpha_composite(f, (c * 32, r * 48))
            meta['animations'][an] = {'row': r, 'frames': len(frames), 'fps': fps, 'loop': loop}
        im.save(f'{out}/npc/{name}/{name}.png')
        json.dump(meta, open(f'{out}/npc/{name}/{name}.json', 'w'), indent=2)

if __name__ == '__main__':
    out = sys.argv[1]
    build(out)
    from hero48 import frame as hf
    bg = Image.new('RGBA', (140, 64), PAL['B2'])
    bg.alpha_composite(hf(), (4, 6)); bg.alpha_composite(keeper_frame(), (50, 14)); bg.alpha_composite(tessa_frame(), (90, 14))
    bg.resize((140 * 8, 64 * 8), Image.NEAREST).save('npc_preview.png')
