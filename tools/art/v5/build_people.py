"""Overchurch v5 hero and NPCs: Gemini pixel-art pose sheets (art_src/concepts/px_*.png) -> game grid.

Same pipeline as build5.py (keyed, majority-vote pixelized, shared palette, outlined) so every character
shares one chunky pixel style.
usage: py build_people.py <assets/sprites> [hero] [npc names...]
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from build5 import clean, place, breathe, write_sheet, CONC          # noqa: E402
from px import key, split, pixelize2, palette_from, outline, despeckle  # noqa: E402
from paint import flash                                            # noqa: E402


def poses_from(sheets, colors, sat=1.0, contrast=1.05, ol=0.2):
    """sheets: [(file, scale)] -> list of (img, (ax, ay)) with one shared palette."""
    parts = []
    for f, sc in sheets:
        for _, p, _ in split(key(Image.open(os.path.join(CONC, f)))):
            parts.append((p, sc))
    pal = palette_from([p for p, _ in parts], sum(s for _, s in parts) / len(parts), colors, contrast=contrast, sat=sat)
    out = []
    for p, sc in parts:
        im = despeckle(clean(outline(pixelize2(p, sc, pal, ss=4, contrast=contrast, sat=sat), k=ol)), 1)
        al = np.array(im)[..., 3] > 0
        band = al[int(im.height * 0.5):int(im.height * 0.85)]
        ax = float(np.median(np.nonzero(band)[1])) if band.any() else im.width / 2
        out.append((im, (ax, im.height - 1)))
    return out


def swoosh(f, cx, cy, r, a0, a1, w=2):
    d = ImageDraw.Draw(f)
    for j, c in enumerate(((236, 228, 206, 255), (196, 186, 160, 200), (140, 132, 120, 150))):
        rr = r - j * 2
        d.arc([cx - rr, cy - rr, cx + rr, cy + rr], a0, a1, fill=c, width=1 if j else w)
    return f


# ============================================================ HERO
def hero():
    sa = 60 / 305            # sheet A: idle pose (hood to feet incl. staff) -> 60 px, like the old hero
    P = poses_from([('px_hero_a.png', sa), ('px_hero_b.png', sa / 0.70)], 16)
    idle, walk, run, strike, jump, jump2, fall, up, down, hurt = P
    FW, FH, PV = 112, 112, [44, 93]

    def b(p, dx=0, dy=0, br=0):
        f, (x, y) = place(FW, FH, PV, p, dx, dy)
        if br: f = breathe(f, y + int(p[0].height * 0.55), br)
        return f
    anims = {}
    anims['idle'] = ([b(idle), b(idle), b(idle, br=1), b(idle, br=1)], 4, True)
    anims['walk'] = ([b(walk), b(walk, dy=-1), b(idle, dx=1), b(idle, br=1), b(walk), b(walk, dy=-1), b(idle, dx=1), b(idle, br=1)], 10, True)
    anims['run'] = ([b(run), b(run, dy=-1), b(run, dy=-2), b(run, dy=-1)] * 2, 14, True)
    anims['jump'] = ([b(jump)], 1, False)
    anims['fall'] = ([b(fall, dx=10)], 1, False)
    anims['land'] = ([b(idle, br=2)], 1, False)
    s1 = swoosh(b(strike, dx=2), PV[0] + 8, PV[1] - 28, 42, -80, 25)
    s2 = swoosh(b(strike, dx=3), PV[0] + 8, PV[1] - 26, 50, -45, 45)
    anims['attack'] = ([b(idle, dx=-1), b(idle, dx=-2, br=1), s1, s2, b(strike, dx=2), b(idle, dx=1), b(idle)], 14, False)
    u1 = swoosh(b(up), PV[0] + 4, PV[1] - 58, 30, 200, 340)
    u2 = swoosh(b(up), PV[0] + 4, PV[1] - 60, 32, 230, 360)
    anims['attack_up'] = ([b(idle), b(idle, br=1), u1, u2, b(idle)], 14, False)
    d1 = swoosh(b(down, dx=10), PV[0] + 8, PV[1] - 16, 22, 30, 150)
    d2 = swoosh(b(down, dx=10, dy=2), PV[0] + 8, PV[1] - 14, 24, 50, 140)
    anims['attack_down'] = ([b(jump), b(jump2), d1, d2, b(jump2)], 14, False)
    anims['hurt'] = ([flash(b(hurt, dx=-2)), b(hurt, dx=-2)], 10, False)
    return anims, FW, FH, PV


if __name__ == '__main__':
    out = sys.argv[1]
    names = sys.argv[2:] or ['hero']
    for n in names:
        if n == 'hero':
            anims, fw, fh, pv = hero()
            write_sheet(anims, fw, fh, pv, f'{out}/hero/hero'); print('hero')
