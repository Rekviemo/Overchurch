"""Hand-authored 24px hero (style A). Interior pixels only; outline is added automatically."""
import numpy as np
from PIL import Image
from pix import PAL, outline

C = {'.': None, 'm': 'M4', 'M': 'M2', 'n': 'M1', 'o': 'M0', 'D': 'D', 's': 'S2', 't': 'S3',
     'r': 'R2', 'q': 'R1', 'a': 'M1', 'y': 'Y1', 'Y': 'Y2', 'g': 'G', 'h': 'M0', 'd': 'D', 'L': 'M3'}

BODY = [
    "................",
    "......mmm.......",
    ".....mmLMM....Y.",
    "....mmLMMMD...y.",
    "...mmLMMDDts..y.",
    "...mLMMMDsss..y.",
    "..mLMMMMDDss..y.",
    ".mmLMMMMDDs...y.",
    ".mLMMMMMnn....y.",
    "..qrrrrrrrr...y.",
    "..qqrrrrrrnn.sy.",
    ".aaqLMMMnnnnnsy.",
    ".aamLMMMMnnn..y.",
    ".aamLMMMMMnn..y.",
    "..mmLMMMMMnn..y.",
    "..mLMMMMMMMnn.y.",
    ".mLMMMMMMMMnn.y.",
    ".mMmMMmMMMnno.y.",
    "..............y.",
    "..............y.",
    "..............y.",
    "..............y.",
    "..............y.",
    "................",
]
W, H = 16, 24

def grid_to_img(rows):
    a = np.zeros((H, W, 4), np.uint8)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if C.get(ch):
                a[y, x] = PAL[C[ch]]
    return a

def legs(a, front, back, y0=18, hipx=6, rows=4):
    """Two legs as 2px slanted strips from the hip to the foot offset; boots at the bottom."""
    for off, col in ((back, 'M0'), (front, 'G')):
        hx = hipx + (1 if col == 'G' else -1)
        for i in range(rows):
            x = hx + round(off * i / max(1, rows - 1))
            a[y0 + i, x:x + 2] = PAL[col]
        fx = hx + off
        a[y0 + rows, fx:fx + 3] = PAL['D']

def frame(front=0, back=0, bob=0, breathe=0, tuck=False):
    a = grid_to_img(BODY)
    if breathe:
        a[1:9] = a[0:8].copy(); a[0] = 0
    if tuck:
        for i, (fx, bx) in enumerate(((1, -1), (2, 0))):
            a[18 + i, 5 + bx:7 + bx] = PAL['M0']; a[18 + i, 7 + fx:9 + fx] = PAL['G']
        a[20, 5:11] = PAL['D']
    else:
        legs(a, front, back)
    if bob:
        a = np.roll(a, -bob, axis=0)
    # pad to 24x32 cell (1px outline room, feet on row 30)
    cell = np.zeros((32, 24, 4), np.uint8)
    cell[32 - H - 1:31, 4:4 + W] = a[:H]
    return outline(Image.fromarray(cell))

ANIMS = {
    'idle': ([frame(), frame(), frame(breathe=1), frame(breathe=1)], 4),
    'walk': ([frame(f, -f, bob=1 if f == 0 else 0) for f in (3, 2, 0, -2, -3, -2, 0, 2)], 10),
    'jump': ([frame(tuck=True)], 1),
    'fall': ([frame(1, -1)], 1),
}

def sheet(path_png, path_json):
    import json
    names = list(ANIMS)
    cols = max(len(ANIMS[n][0]) for n in names)
    im = Image.new('RGBA', (cols * 24, len(names) * 32))
    meta = {'frame_w': 24, 'frame_h': 32, 'pivot': [12, 31], 'facing': 'right', 'animations': {}}
    for r, n in enumerate(names):
        frames, fps = ANIMS[n]
        for c, f in enumerate(frames):
            im.alpha_composite(f, (c * 24, r * 32))
        meta['animations'][n] = {'row': r, 'frames': len(frames), 'fps': fps, 'loop': n in ('idle', 'walk')}
    im.save(path_png)
    json.dump(meta, open(path_json, 'w'), indent=2, ensure_ascii=False)
    return im

if __name__ == '__main__':
    im = sheet('hero_a.png', 'hero_a.json')
    bg = Image.new('RGBA', im.size, PAL['B3']); bg.alpha_composite(im)
    bg.resize((im.width * 8, im.height * 8), Image.NEAREST).save('hero_a_preview.png')
