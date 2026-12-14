"""Enemies added by the audit thread (2026-12-11).
  page_swirl — enemy_floater (Archive): a whirl of loose pages around an ink-dark core. 48x48, pivot centre.
  scribe     — ranged Archive servant: masked copyist who flicks ink blots. Humanoid 96x72, pivot [30,70].
usage: python3 foes2.py <out_sprites_dir>"""
import os, sys, math
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, outline, glow
import folk
folk.FW = 96
from folk import figure, walk, FH, PX, GY
from mech import write_sheet
import people  # noqa

FW = 96
SCRIBE = dict(coat=('Y0', 'Y1', 'Y2'), legs=('D', 'G'), robe=2, head='mask', hoodc=('H1', 'H3'), maskc='W',
              height=0.98, bulk=5, stoop=10, extras=['wide_sleeves'], hem='K', belt='R2', item='quill')


def page(d, c, ang, w=7, h=5, col=None):
    ca, sa = math.cos(ang), math.sin(ang)
    pts = []
    for px, py in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)):
        pts.append((c[0] + px * ca - py * sa, c[1] + px * sa + py * ca))
    d.polygon(pts, fill=col or PAL['W'])
    # строка текста
    d.line([((pts[0][0] + pts[3][0]) / 2 + 1, (pts[0][1] + pts[3][1]) / 2), ((pts[1][0] + pts[2][0]) / 2 - 1, (pts[1][1] + pts[2][1]) / 2)], fill=PAL['L'])


def swirl(t, flash=False, scatter=0.0, n=7):
    im = Image.new('RGBA', (48, 48)); d = ImageDraw.Draw(im)
    cx, cy = 24, 24 + 2 * math.sin(t * 2)
    if scatter < 1.0:
        r0 = 6 * (1 - scatter)
        d.ellipse([cx - r0, cy - r0, cx + r0, cy + r0], fill=PAL['K'])
        if r0 > 2:
            d.ellipse([cx - r0 + 2, cy - r0 + 2, cx + r0 - 2, cy + r0 - 2], fill=PAL['R0'])
            # два бледных «глаза»-кляксы
            d.point((cx - 2, cy - 1), fill=PAL['Y3']); d.point((cx + 2, cy - 1), fill=PAL['Y3'])
    for k in range(n):
        a = t + k * math.tau / n
        rad = 12 + 3 * math.sin(t * 3 + k) + scatter * 14
        px = cx + math.cos(a) * rad
        py = cy + math.sin(a) * rad * 0.55 + scatter * scatter * 10
        col = PAL['W'] if k % 3 else PAL['Y3']
        page(d, (px, py), a + math.pi / 2 + scatter * 3 * (1 if k % 2 else -1), col=col)
    im = outline(im)
    if flash:
        a = np.array(im).astype(np.float32); m = a[..., 3] > 0; a[m, :3] = a[m, :3] * 0.3 + 180
        im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    if scatter > 0:
        a = np.array(im); a[..., 3] = (a[..., 3] * (1 - scatter * 0.8)).astype(np.uint8); im = Image.fromarray(a)
    return im


def scribe_sheet(out):
    s = SCRIBE
    w = walk(8, 12, 8)
    walk_fr = [figure(s, **dict(p, fa=(40, -30), ba=(-6, -10), item_angle=70)) for p in w]
    # замах: перо назад-вверх (кадры 0-1), бросок (2), возврат (3)
    attack = [figure(s, fa=(f, -40), ba=(-12, -10), item_angle=ia, lean=l)
              for f, ia, l in ((-60, 150, -6), (-90, 170, -8), (90, 20, 10), (50, 40, 4))]
    hurt = [figure(s, lean=-8, dx=-2, flash=True, item_angle=70), figure(s, lean=-6, dx=-2, item_angle=70)]
    death = [figure(s, lean=10 + k * 10, crouch=k * 4, fade=1 - k * 0.18, fa=(60 - k * 10, -20), item_angle=70) for k in range(5)]
    # кадр броска: клякса у кончика пера с отблеском
    a2 = attack[1].copy(); a2 = glow(a2, PX + 4, GY - 62, 8, PAL['R3'], 0.5); attack[1] = a2
    anims = {'walk': (walk_fr, 8, True), 'attack': (attack, 10, False), 'hurt': (hurt, 10, False), 'death': (death, 8, False)}
    os.makedirs(f'{out}/enemies/scribe', exist_ok=True)
    write_sheet(anims, FW, FH, [PX, GY + 1], f'{out}/enemies/scribe/scribe')
    return walk_fr[0]


if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(f'{out}/enemies/page_swirl', exist_ok=True)
    write_sheet({'fly': ([swirl(k * math.tau / 8) for k in range(8)], 10, True),
                 'hurt': ([swirl(0, flash=True), swirl(0.3)], 10, False),
                 'death': ([swirl(k * 0.4, scatter=k / 6) for k in range(6)], 12, False)},
                48, 48, [24, 24], f'{out}/enemies/page_swirl/page_swirl')
    first = scribe_sheet(out)
    prev = Image.new('RGBA', (96 * 2 + 48, 72), PAL['B2'])
    prev.alpha_composite(first, (0, 0))
    print('ok')
