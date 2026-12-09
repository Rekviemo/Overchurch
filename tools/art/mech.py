"""Gameplay sprites: patrol enemy, spikes, gate, relic pickup, scripture page; UI: dialogue frame, portraits, health."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, outline, hx
from npc import grid, shade_pass, keeper_frame, tessa_frame
from hero48 import frame as hero_frame

# ---------- enemy: grey faceless acolyte with a hand bell (draft, no lore attached)
AC = {'1': 'L', '2': 'l', '3': 'g', '4': 'G', '5': 'D', 'v': 'K', 'y': 'Y2', 'Y': 'Y1', 'c': 'Y0', 'r': 'R1'}
ACOLYTE = [
    ".......2222",
    ".....122333",
    "....1223333",
    "...12233334",
    "...1223vvvv",
    "...122vvvvv",
    "...122vvvv4",
    "...12233vv4",
    "..1223333344",
    "..12233333344",
    ".122333333344",
    ".1223333333444",
    ".12233333334433",
    ".1223333333443Y",
    ".122333r33334.yy",
    ".122333r3333.yyyy",
    "..122333r3334.c",
    "..122333r33344",
    "..1223333r3344",
    "..1223333r33344",
    "..12233333r3344",
    "..12233333r3344",
    ".122333333r33344",
    ".1223333333333344",
    ".1223333333333344",
    ".12233333333333344",
    "122333333333333344",
    "122333333333333344",
    "1223333333333333445",
    "1223333333333333445",
    "4445444544454445",
]

def acolyte(sway=0, bob=0, flash=False, sink=0, fade=0.0):
    W, H = 32, 40
    a = shade_pass(grid(ACOLYTE, AC, 20, len(ACOLYTE)))
    if sway:  # hem sways while gliding
        a[22:] = np.roll(a[22:], sway, axis=1)
    im = Image.new('RGBA', (W, H))
    body = Image.fromarray(a)
    if sink:  # collapse: squash vertically into the floor
        nh = max(2, body.height - sink)
        body = body.resize((body.width + sink // 3, nh), Image.NEAREST)
    im.alpha_composite(body, (6, H - 2 - body.height - bob))
    im = outline(im)
    a = np.array(im).astype(np.float32)
    m = a[..., 3] > 0
    if flash:
        a[m, :3] = a[m, :3] * 0.3 + np.array([214, 207, 194]) * 0.7
    if fade:
        rng = np.random.default_rng(int(fade * 10))
        holes = rng.random(m.shape) < fade
        a[m & holes, 3] = 0
        a[m & ~holes, :3] *= (1 - fade * 0.4)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))

ENEMY = {
    'walk': ([acolyte(s, b) for s, b in ((0, 0), (1, 1), (1, 1), (0, 0), (-1, 1), (-1, 1))], 8, True),
    'hurt': ([acolyte(flash=True), acolyte(-1)], 10, False),
    'death': ([acolyte(flash=True), acolyte(sink=8, fade=0.15), acolyte(sink=16, fade=0.45), acolyte(sink=22, fade=0.8)], 8, False),
}

def write_sheet(anims, fw, fh, pivot, path):
    cols = max(len(f) for f, _, _ in anims.values())
    im = Image.new('RGBA', (cols * fw, len(anims) * fh))
    meta = {'frame_w': fw, 'frame_h': fh, 'pivot': pivot, 'facing': 'right', 'animations': {}}
    for r, (n, (frames, fps, loop)) in enumerate(anims.items()):
        for c, f in enumerate(frames): im.alpha_composite(f, (c * fw, r * fh))
        meta['animations'][n] = {'row': r, 'frames': len(frames), 'fps': fps, 'loop': loop}
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path + '.png'); json.dump(meta, open(path + '.json', 'w'), indent=2)
    return im

# ---------- world pieces
def spikes():
    a = np.zeros((16, 16, 4), np.uint8)
    for i, x in enumerate(range(1, 16, 5)):
        for y in range(6, 15):
            w = (y - 5) // 3
            a[y, x - w:x + w + 1] = PAL['l']; a[y, x - w] = PAL['L']; a[y, min(15, x + w)] = PAL['g']
        a[5, x] = PAL['W']
        a[11 + i % 2, x] = PAL['R1']  # rust
    a[14:16, :] = PAL['G']; a[14, :] = PAL['g']
    return outline(Image.fromarray(a))

def gate():
    """Iron portcullis 32x64 with the three-ring emblem; opens by rising (engine)."""
    im = canvas(32, 64); d = ImageDraw.Draw(im)
    for x in range(2, 32, 6):
        d.rectangle([x, 0, x + 2, 59], fill=PAL['G']); d.line([x, 0, x, 59], fill=PAL['l'])
        d.polygon([(x, 59), (x + 2, 59), (x + 1, 63)], fill=PAL['l'])
    for y in (6, 30, 52):
        d.rectangle([0, y, 31, y + 2], fill=PAL['D']); d.line([0, y, 31, y], fill=PAL['g'])
    for cy in (12, 19, 26):
        d.ellipse([12, cy - 3, 19, cy + 3], outline=PAL['Y1']); d.point((15, cy), fill=PAL['Y2'])
    d.line([15, 9, 15, 29], fill=PAL['Y0'])
    for _ in range(14):
        x, y = np.random.randint(0, 32), np.random.randint(0, 60)
        if im.getpixel((int(x), int(y)))[3]: d.point((int(x), int(y)), fill=PAL['R1'])
    return outline(im)

def relic(t):
    """Small bell-shaped relic, 4-frame shimmer (t = 0..3)."""
    im = canvas(16, 16); d = ImageDraw.Draw(im)
    d.polygon([(5, 12), (6, 6), (8, 4), (10, 6), (11, 12)], fill=PAL['Y2'])
    d.line([6, 6, 5, 12], fill=PAL['Y3']); d.line([10, 6, 11, 12], fill=PAL['Y1'])
    d.rectangle([4, 12, 12, 13], fill=PAL['Y1']); d.point((8, 14), fill=PAL['Y0'])
    d.point((8, 3), fill=PAL['Y3'])
    im = outline(im)
    d = ImageDraw.Draw(im)
    sp = [(3, 3), (13, 5), (2, 10), (13, 12)][t]
    d.point(sp, fill=PAL['O3']); d.point((7 + (t % 2), 7), fill=PAL['W'])
    return im

def page(t):
    """Loose scripture page, gently floating (4 frames)."""
    im = canvas(16, 16); d = ImageDraw.Draw(im)
    y = 3 + [0, 1, 1, 0][t]
    d.polygon([(3, y), (12, y - 1), (13, y + 9), (4, y + 10)], fill=PAL['W'])
    d.line([12, y - 1, 13, y + 9], fill=PAL['L'])
    for k in range(3): d.line([5, y + 2 + k * 2, 11, y + 1 + k * 2], fill=PAL['l'])
    d.point((5, y + 8), fill=PAL['R2'])
    return outline(im)

# ---------- UI
def dialogue_frame():
    """48x48 nine-slice (16px corners): dark panel, faded-gold double border, ring ornaments in corners."""
    im = canvas(48, 48); d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 47, 47], fill=PAL['K'])
    d.rectangle([2, 2, 45, 45], fill=hx('141119') + ()[:0])
    d.rectangle([1, 1, 46, 46], outline=PAL['Y1']); d.rectangle([3, 3, 44, 44], outline=PAL['Y0'])
    for cx, cy in ((5, 5), (42, 5), (5, 42), (42, 42)):
        d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=PAL['K'], outline=PAL['Y2']); d.point((cx, cy), fill=PAL['Y3'])
    for x in range(12, 36, 4): d.point((x, 1), fill=PAL['Y2']); d.point((x, 46), fill=PAL['Y2'])
    return im

def portrait(fr, box, name_col):
    """64x64 bust: the sprite's head and shoulders at 2x inside a gold frame."""
    head = fr.crop(box).resize(((box[2] - box[0]) * 2, (box[3] - box[1]) * 2), Image.NEAREST)
    im = canvas(64, 64); d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 63, 63], fill=PAL['K']); d.rectangle([2, 2, 61, 61], fill=name_col)
    a = np.array(im); yy = np.arange(64)[:, None]
    a[2:62, 2:62, :3] = (a[2:62, 2:62, :3] * (1 - (yy[2:62] / 64) * 0.5)).astype(np.uint8)
    im = Image.fromarray(a)
    im.alpha_composite(head, ((64 - head.width) // 2, 64 - head.height - 2))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 63, 63], outline=PAL['Y1']); d.rectangle([1, 1, 62, 62], outline=PAL['Y0'])
    return im

def flame(full):
    im = canvas(12, 16); d = ImageDraw.Draw(im)
    d.rectangle([4, 8, 7, 15], fill=PAL['W'] if full else PAL['l']); d.line([7, 9, 7, 15], fill=PAL['L'] if full else PAL['g'])
    if full:
        d.polygon([(5, 1), (3, 5), (5, 7), (7, 7), (8, 4)], fill=PAL['O1'])
        d.polygon([(5, 3), (4, 5), (5, 7), (6, 7), (7, 5)], fill=PAL['O3'])
    else:
        d.line([5, 6, 5, 7], fill=PAL['D']); d.point((6, 4), fill=PAL['l'])
    return outline(im)

def prompt():
    im = canvas(9, 7); d = ImageDraw.Draw(im)
    d.polygon([(0, 0), (8, 0), (4, 5)], fill=PAL['Y3']); d.line([0, 0, 8, 0], fill=PAL['O3'])
    return outline(im)

def build(out):
    S = f'{out}'
    write_sheet(ENEMY, 32, 40, [15, 38], f'{S}/enemies/acolyte/acolyte')
    os.makedirs(f'{S}/props/common', exist_ok=True); os.makedirs(f'{S}/ui', exist_ok=True)
    spikes().save(f'{S}/props/common/spikes.png')
    gate().save(f'{S}/props/common/gate.png')
    write_sheet({'idle': ([relic(t) for t in range(4)], 6, True)}, 16, 16, [8, 15], f'{S}/props/common/relic')
    write_sheet({'idle': ([page(t) for t in range(4)], 4, True)}, 16, 16, [8, 15], f'{S}/props/common/scripture_page')
    dialogue_frame().save(f'{S}/ui/dialogue_frame.png')
    portrait(hero_frame(), (20, 3, 48, 29), PAL['B1']).save(f'{S}/ui/portrait_traveler.png')
    portrait(keeper_frame(), (8, 6, 36, 32), PAL['B1']).save(f'{S}/ui/portrait_keeper.png')
    portrait(tessa_frame(), (2, 3, 30, 29), PAL['B1']).save(f'{S}/ui/portrait_tessa.png')
    flame(True).save(f'{S}/ui/health_full.png'); flame(False).save(f'{S}/ui/health_empty.png')
    prompt().save(f'{S}/ui/interact_prompt.png')

if __name__ == '__main__':
    build(sys.argv[1])
