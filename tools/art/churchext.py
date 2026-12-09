"""Prologue: the little church in the wasteland, rebuilt at a scale that dwarfs the hero (hero ~60px).
320x330, anchored bottom-centre; the door is at the horizontal centre (x=160) so the 'use' point lines up.
Windows (three outside, one lit) sit to the right of the door, where the room's 'inspect' point is.
"""
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, outline, glow, hx
from masonry import rich_stone
from scene import lancet_mask
from deco import rings_sigil

P = PAL
CW, CH = 320, 330

def church_exterior():
    im = canvas(CW, CH)
    a = np.array(im)
    ground = CH - 4
    STONE = [P['K'], P['D'], P['G'], P['g'], P['l'], P['L']]
    st = np.array(rich_stone(CW, CH, STONE, seed=11, course=(8, 11), block=(12, 28)))
    st_dark = np.array(rich_stone(CW, CH, [P['K'], P['D'], P['D'], P['G'], P['g'], P['l']], seed=12, course=(8, 11), block=(12, 28)))
    yy, xx = np.mgrid[0:CH, 0:CW]
    # nave body (x 70..312), tower (x 8..92)
    nave = (xx >= 70) & (xx <= 312) & (yy >= 150) & (yy <= ground)
    tower = (xx >= 10) & (xx <= 92) & (yy >= 62) & (yy <= ground)
    a[nave] = st[nave]; a[tower] = st_dark[tower]
    im = Image.fromarray(a); d = ImageDraw.Draw(im)
    # roof of the nave: steep, slate, ridge with ring finial
    roof = [(62, 154), (190, 70), (320, 154)]
    d.polygon(roof, fill=P['B1'])
    for k, y in enumerate(range(78, 154, 5)):
        t = (y - 70) / 84
        x0, x1 = 190 - 128 * t, 190 + 130 * t
        d.line([x0 + 2, y, x1 - 2, y], fill=P['B0'])
        for x in range(int(x0) + (k % 2) * 4, int(x1), 8): d.point((x, y + 1), fill=P['B2'])
    d.line([62, 154, 190, 70], fill=P['B3'], width=2); d.line([190, 70, 320, 154], fill=P['B0'], width=2)
    d.rectangle([60, 152, 320, 157], fill=P['G']); d.line([60, 152, 320, 152], fill=P['l'])
    # buttresses along the nave
    for bx in (112, 222, 300):
        d.polygon([(bx - 6, ground), (bx - 6, 168), (bx, 160), (bx + 6, 168), (bx + 6, ground)], fill=P['g'])
        d.line([bx - 6, 168, bx - 6, ground], fill=P['l']); d.line([bx + 6, 168, bx + 6, ground], fill=P['D'])
        for y in (200, 250): d.line([bx - 6, y, bx + 6, y - 3], fill=P['l'])
    # plinth course
    d.rectangle([66, ground - 14, 316, ground], fill=P['G']); d.line([66, ground - 14, 316, ground - 14], fill=P['l'])
    # tower details: corner quoins, slit windows, belfry with the bell, spire
    for y in range(66, ground, 12):
        d.rectangle([10, y, 16 + (y // 12 % 2) * 4, y + 10], fill=P['g'])
        d.rectangle([86 - (y // 12 % 2) * 4, y, 92, y + 10], fill=P['G'])
    for sy in (190, 240):
        d.rectangle([48, sy, 53, sy + 18], fill=P['K']); d.ellipse([48, sy - 3, 53, sy + 2], fill=P['K'])
    bm = lancet_mask(CH, CW, 30, 72, 92, 132)
    b = np.array(im); b[bm] = P['K']; im = Image.fromarray(b); d = ImageDraw.Draw(im)
    d.polygon([(38, 126), (64, 126), (60, 108), (51, 100), (42, 108)], fill=P['Y0'])  # the bell
    d.line([42, 108, 38, 126], fill=P['Y1']); d.line([38, 126, 64, 126], fill=P['Y2']); d.point((51, 129), fill=P['Y1'])
    d.line([51, 88, 51, 100], fill=P['M1'])
    d.rectangle([26, 132, 76, 136], fill=P['l']); d.rectangle([26, 136, 76, 138], fill=P['D'])
    for x in range(28, 76, 6): d.rectangle([x, 134, x + 2, 136], fill=P['G'])
    d.polygon([(4, 64), (51, 0 + 8), (98, 64)], fill=P['B1'])
    for y in range(14, 64, 5):
        t = (y - 8) / 56; d.line([51 - 47 * t + 2, y, 51 + 47 * t - 2, y], fill=P['B0'])
    d.line([4, 64, 51, 8], fill=P['B3'], width=2)
    d.rectangle([2, 62, 100, 66], fill=P['G']); d.line([2, 62, 100, 62], fill=P['l'])
    d.line([51, 0, 51, 8], fill=P['Y1']); rings_sigil(d, 51, 3, 2, P['Y2'])
    # rose window under the gable
    d.ellipse([172, 96, 208, 132], fill=P['D']); d.ellipse([175, 99, 205, 129], fill=P['K'])
    for k in range(8):
        ang = k * np.pi / 4
        d.line([190, 114, 190 + 14 * np.cos(ang), 114 + 14 * np.sin(ang)], fill=P['G'])
    d.ellipse([186, 110, 194, 118], fill=P['Y0'])
    # door: deep pointed portal with mouldings and a lantern
    dm_outer = lancet_mask(CH, CW, 136, 184, 260, ground)
    dm_mid = lancet_mask(CH, CW, 141, 179, 264, ground)
    dm_in = lancet_mask(CH, CW, 146, 174, 268, ground)
    b = np.array(im)
    b[dm_outer] = P['l']; b[dm_mid] = P['G']; b[dm_in] = P['M1']
    im = Image.fromarray(b); d = ImageDraw.Draw(im)
    for x in (153, 160, 167): d.line([x, 252, x, ground - 1], fill=P['M0'])
    for y in (278, 304): d.rectangle([147, y, 173, y + 2], fill=P['D'])
    d.ellipse([166, 290, 170, 294], fill=P['Y2'])
    d.rectangle([128, ground - 2, 192, ground + 2], fill=P['l']); d.rectangle([132, ground - 6, 188, ground - 2], fill=P['g'])
    rings_sigil(d, 160, 244, 3, P['Y1'])
    # wall lantern beside the door
    d.line([196, 262, 204, 262], fill=P['D']); d.rectangle([200, 264, 208, 276], fill=P['O2']); d.rectangle([199, 262, 209, 264], fill=P['G'])
    d.rectangle([199, 276, 209, 278], fill=P['G']); d.line([204, 264, 204, 276], fill=P['D'])
    # three tall windows on the right of the door: the first lit, the others dark
    lights = [(204, 270)]
    for i, wx in enumerate((236, 262, 288)):
        if wx == 262 or wx == 288:
            pass
    for i, wx in enumerate((210, 246, 282)):
        wm = lancet_mask(CH, CW, wx - 8, wx + 8, 190, 238)
        wr = lancet_mask(CH, CW, wx - 11, wx + 11, 187, 241)
        b = np.array(im); b[wr & ~wm] = P['l']; b[wm] = P['O1'] if i == 0 else P['K']; im = Image.fromarray(b); d = ImageDraw.Draw(im)
        if i == 0:
            d.rectangle([wx - 5, 192, wx + 5, 237], fill=P['O2']); d.rectangle([wx - 2, 200, wx + 2, 232], fill=P['O3'])
            lights.append((wx, 214))
        d.line([wx, 180, wx, 238], fill=P['D']); d.line([wx - 8, 212, wx + 8, 212], fill=P['D'])
        d.rectangle([wx - 12, 240, wx + 12, 243], fill=P['l'])
    # left wall of nave between tower and door: a small dark window
    lm = lancet_mask(CH, CW, 104, 118, 214, 236)
    b = np.array(im); b[lm] = P['K']; im = Image.fromarray(b); d = ImageDraw.Draw(im)
    # weathering: cracks, missing stones, damp at the base, dry vines
    rng = np.random.default_rng(5)
    for (x, y, n) in ((80, 180, 14), (230, 280, 10), (300, 200, 12), (40, 150, 18)):
        for i in range(n): d.point((x + int(rng.integers(-1, 2)) + i // 4, y + i), fill=P['K'])
    for x in range(70, 312, 2):
        if rng.random() < 0.5: d.line([x, ground - 14, x, ground - 14 - int(rng.integers(2, 10))], fill=P['D'])
    for vx in (96, 296):
        y = ground
        for k in range(80):
            vx += int(rng.integers(-1, 2)); y -= 1
            d.point((vx, y), fill=P['M1'] if k % 5 else P['Y0'])
    # rubble and a stone ring-marker at the foot
    for (x, w, h) in ((4, 18, 8), (24, 10, 5), (296, 22, 9)):
        d.polygon([(x, ground + 3), (x + 2, ground + 3 - h), (x + w - 3, ground + 4 - h), (x + w, ground + 3)], fill=P['g'])
    im = outline(im)
    # dusk tint, keep the warm light
    a = np.array(im).astype(np.float32)
    warm = (a[..., 0] > 200) & (a[..., 1] > 120)
    a[~warm, :3] *= np.array([0.66, 0.6, 0.72])
    im = Image.fromarray(a.astype(np.uint8))
    for (x, y) in lights: im = glow(im, x, y, 46, P['O1'], 0.3)
    # glow must not paint outside the silhouette alpha... keep alpha as is
    return im

if __name__ == '__main__':
    import sys
    church_exterior().save(sys.argv[1] if len(sys.argv) > 1 else 'church_exterior.png')
