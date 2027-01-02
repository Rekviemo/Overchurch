"""Wall pieces with a doorway, so doors and gates aren't standing in the air.
112x120, bottom edge on the floor, opening at the bottom centre (48 wide x 72 tall) fits door_closed/open (40x64) and gate (32x64).
usage: python3 doorways.py <out_sprites_dir>"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, outline
from masonry import rich_stone
from scene import lancet_mask
from deco import rings_sigil
import people  # noqa: registers extra palette ramps (A0..A3, V0..V4)

P = PAL; W, H = 112, 120

def ragged_top(a, seed):
    rng = np.random.default_rng(seed)
    y = 6
    for x in range(W):
        y = int(np.clip(y + rng.integers(-1, 2), 0, 12))
        a[:y, x] = 0
    return a

def doorway_temple():
    st = np.array(rich_stone(W, H, [P['K'], P['B0'], P['B1'], P['B2'], P['B3'], P['B4']], seed=7, course=(8, 10), block=(10, 22)))
    a = ragged_top(st.copy(), 3)
    m_out = lancet_mask(H, W, 28, 84, 58, H); m_mid = lancet_mask(H, W, 31, 81, 61, H); m_in = lancet_mask(H, W, 32, 80, 63, H)
    a[m_out & ~m_mid] = P['B4']; a[m_mid & ~m_in] = P['B2']; a[m_in] = 0
    im = Image.fromarray(a); d = ImageDraw.Draw(im)
    # jambs with columnettes, keystone with the three rings, threshold
    for x in (26, 82):
        d.rectangle([x, 64, x + 3, H - 1], fill=P['B3']); d.line([x, 64, x, H - 1], fill=P['B4'])
        d.rectangle([x - 1, 62, x + 4, 64], fill=P['Y1'])
    d.polygon([(52, 18), (60, 18), (58, 28), (54, 28)], fill=P['B4']); rings_sigil(d, 56, 22, 2, P['Y1'])
    d.rectangle([22, H - 3, 90, H - 1], fill=P['B3']); d.line([22, H - 3, 90, H - 3], fill=P['B5'])
    return outline(im)

def doorway_village():
    a = np.zeros((H, W, 4), np.uint8)
    plaster = np.array(rich_stone(W, H, [P['M0'], P['M1'], P['M2'], P['M3'], P['M4'], P['W']], seed=9, course=(9, 12), block=(14, 30), streaks=True))
    a[:] = plaster; a = ragged_top(a, 5)
    im = Image.fromarray(a); d = ImageDraw.Draw(im)
    # timber frame
    for x in (0, 104): d.rectangle([x, 4, x + 7, H - 1], fill=P['A0']); d.line([x + 1, 4, x + 1, H - 1], fill=P['A2'])
    d.rectangle([0, 14, W - 1, 19], fill=P['A0']); d.line([0, 14, W - 1, 14], fill=P['A2'])
    d.line([8, 20, 30, 46], fill=P['A0'], width=4); d.line([104, 20, 82, 46], fill=P['A0'], width=4)
    # rounded doorway with a wooden lintel and stone surround
    a = np.array(im); yy, xx = np.mgrid[0:H, 0:W]
    surround = ((xx - 56) ** 2 / 28 ** 2 + (yy - 62) ** 2 / 18 ** 2 <= 1) | ((xx >= 28) & (xx <= 84) & (yy >= 62))
    hole = ((xx - 56) ** 2 / 24 ** 2 + (yy - 64) ** 2 / 15 ** 2 <= 1) | ((xx >= 32) & (xx <= 80) & (yy >= 64))
    a[surround & ~hole] = P['g']; a[hole] = 0
    im = Image.fromarray(a); d = ImageDraw.Draw(im)
    for k in range(-24, 25, 8):
        y = 64 - int(15 * (1 - (k / 26) ** 2) ** 0.5)
        d.line([56 + k, y - 1, 56 + k * 1.15, y - 4], fill=P['G'])
    d.rectangle([24, H - 3, 88, H - 1], fill=P['g']); d.line([24, H - 3, 88, H - 3], fill=P['L'])
    # little lamp bracket and a hanging sign board (blank)
    d.line([92, 40, 100, 40], fill=P['D']); d.rectangle([94, 42, 99, 49], fill=P['O2']); d.line([94, 42, 99, 42], fill=P['G'])
    return outline(im)

if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(f'{out}/props/common', exist_ok=True); os.makedirs(f'{out}/props/lantern_village', exist_ok=True)
    doorway_temple().save(f'{out}/props/common/doorway_temple.png')
    doorway_village().save(f'{out}/props/lantern_village/doorway_village.png')
