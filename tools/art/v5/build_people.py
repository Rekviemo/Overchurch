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


def unthread(im):
    """Drop 1-px-thick runs (pixels with nothing above and below, or nothing left and right)."""
    a = np.array(im); al = a[..., 3] > 0
    up = np.zeros_like(al); up[1:] = al[:-1]
    dn = np.zeros_like(al); dn[:-1] = al[1:]
    lf = np.zeros_like(al); lf[:, 1:] = al[:, :-1]
    rt = np.zeros_like(al); rt[:, :-1] = al[:, 1:]
    a[al & ((~up & ~dn) | (~lf & ~rt)), 3] = 0
    return Image.fromarray(a)


def swap_item(im, name):
    """Noema: remove the glowing light from her hand. Ivel: the tool in his hand becomes an orange shard."""
    from scipy import ndimage
    a = np.array(im).astype(int); al = a[..., 3] > 0
    r, g, bl = a[..., 0], a[..., 1], a[..., 2]
    if name == 'noema':
        m = al & (r > 190) & (g > 170)
    else:
        m = al & (abs(r - g) < 14) & (abs(g - bl) < 18) & (r > 95)
        m[:, :im.width // 2] = False
    m = ndimage.binary_dilation(m, iterations=1) & al
    if not m.any(): return im
    ys, xs = np.nonzero(m)
    idx = ndimage.distance_transform_edt(m, return_distances=False, return_indices=True)
    a[m] = a[idx[0][m], idx[1][m]]
    if name == 'ivel':   # erase what stuck out past the hand, then draw the shard
        out = Image.fromarray(a.astype(np.uint8))
        d = ImageDraw.Draw(out)
        cx, cy = int(xs.mean()), int(ys.mean())
        d.polygon([(cx - 2, cy + 3), (cx + 3, cy + 3), (cx, cy - 3)], fill=(226, 150, 52, 255), outline=(70, 36, 20, 255))
        return out
    return Image.fromarray(a.astype(np.uint8))


def drop_lines(im):
    """Remove capture artefacts: thin lines (page edges) and the mouse cursor."""
    from scipy import ndimage
    a = np.array(im); al = a[..., 3] > 0
    lab, n = ndimage.label(al)
    for i, sl in enumerate(ndimage.find_objects(lab)):
        h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if min(h, w) < 8 or h * w < 900:
            a[lab == i + 1, 3] = 0
    return Image.fromarray(a)


# ============================================================ NPCs
# name: (height of the standing pose incl. head and held items, colours)
NPC = {'keeper': 54, 'tessa': 54, 'abbot': 58, 'vedran': 56, 'gash': 54, 'court_guard': 66, 'villager_woman': 54,
       'villager_child': 42, 'villager_old': 52, 'noema': 55, 'ivel': 56}


def npc(name, ui=None):
    src = drop_lines(key(Image.open(os.path.join(CONC, f'px_{name}.png'))))
    parts = split(src)[-3:]                       # stand, walk A, walk B (a leading copy of the reference is skipped)
    sc = NPC[name] / parts[0][1].height
    pal = palette_from([p for _, p, _ in parts], sc, 14)
    P = []
    for _, p, _ in parts:
        im = despeckle(clean(unthread(outline(pixelize2(p, sc, pal, ss=4), k=0.2))), 1)
        al = np.array(im)[..., 3] > 0
        band = al[int(im.height * 0.5):int(im.height * 0.85)]
        P.append((im, (float(np.median(np.nonzero(band)[1])), im.height - 1)))
    stand, wa, wb = P
    FW, FH, PV = 64, 72, [30, 70]

    def b(p, dx=0, dy=0, br=0):
        f, (x, y) = place(FW, FH, PV, p, dx, dy)
        if br: f = breathe(f, y + int(p[0].height * 0.55), br)
        return f
    anims = {'idle': ([b(stand), b(stand), b(stand, br=1), b(stand, br=1)], 3, True),
             'talk': ([b(stand), b(stand, br=1)], 4, True),
             'walk': ([b(wa), b(wa, dy=-1), b(stand), b(wb), b(wb, dy=-1), b(stand), b(wa), b(wb)], 9, True)}
    if name in ('noema', 'ivel'):   # story variants: Noema's light leaves her hand; Ivel's tool becomes the bell shard
        a0 = np.array(parts[0][1]).astype(int); r, g, bl, al0 = a0[..., 0], a0[..., 1], a0[..., 2], a0[..., 3] > 0
        if name == 'noema':
            m = al0 & (r > 225) & (g > 210)
        else:
            m = al0 & (abs(r - g) < 16) & (abs(g - bl) < 20) & (r > 90) & (r < 200)
            m[:, :a0.shape[1] * 6 // 10] = False; m[:a0.shape[0] // 3] = False
        ys, xs = np.nonzero(m)
        ix, iy = int(xs.mean() * sc), int(ys.mean() * sc)

        def lit(p):
            im = p[0].copy(); d = ImageDraw.Draw(im)
            d.ellipse([ix - 2, iy - 2, ix + 2, iy + 2], fill=(255, 232, 160, 255), outline=(150, 110, 60, 255))
            d.point([(ix, iy), (ix - 1, iy), (ix, iy - 1)], fill=(255, 252, 230, 255))
            return (im, p[1])

        def shard(p):
            im = p[0].copy(); d = ImageDraw.Draw(im)
            d.polygon([(ix - 2, iy + 3), (ix + 3, iy + 3), (ix, iy - 3)], fill=(226, 150, 52, 255), outline=(70, 36, 20, 255))
            return (im, p[1])
        if name == 'noema':
            st2 = lit(stand)
            anims['idle'] = ([b(st2), b(st2), b(st2, br=1), b(st2, br=1)], 3, True)
            anims['talk'] = ([b(st2), b(st2, br=1)], 4, True)
            anims = {'idle': anims['idle'], 'talk': anims['talk'],
                     'idle_pages': ([b(stand), b(stand), b(stand, br=1), b(stand, br=1)], 4, True), 'walk': anims['walk']}
        else:
            def tool(p):
                im = p[0].copy(); d = ImageDraw.Draw(im)
                d.line([(ix - 1, iy), (ix + 3, iy - 2)], fill=(168, 168, 176, 255)); d.line([(ix - 1, iy + 1), (ix + 3, iy + 2)], fill=(120, 120, 130, 255))
                return (im, p[1])
            st1 = tool(stand)
            anims['idle'] = ([b(st1), b(st1), b(st1, br=1), b(st1, br=1)], 3, True)
            anims['talk'] = ([b(st1), b(st1, br=1)], 4, True)
            st2 = shard(stand)
            anims = {'idle': anims['idle'], 'talk': anims['talk'],
                     'idle_after': ([b(st2), b(st2), b(st2, br=1), b(st2, br=1)], 3, True), 'walk': anims['walk']}
    if ui:   # dialogue portrait: head and shoulders of the standing pose, same pixel style
        p0 = parts[0][1]
        bb = p0.getbbox(); w = int(min(bb[2] - bb[0], (bb[3] - bb[1]) * 0.42) * 1.25)
        hb = np.array(p0)[..., 3][int(bb[3] * 0.12):int(bb[3] * 0.3)] > 0
        cx = int(np.median(np.nonzero(hb)[1]))
        box = (cx - w // 2, bb[1] - w // 12, cx + w // 2, bb[1] - w // 12 + w)
        bust_src = p0.crop(box)
        s2 = 60 / bust_src.width
        bust = clean(outline(pixelize2(bust_src, s2, palette_from([bust_src], s2, 16), ss=4), k=0.2), 4)
        frame = Image.open(f'{ui}/portrait_{name}.png').convert('RGBA')
        inner = Image.new('RGBA', (60, 60))
        g = ImageDraw.Draw(inner)
        for yy in range(60):
            c = int(14 + yy * 0.25)
            g.line([(0, yy), (59, yy)], fill=(c, c + 9, c + 22, 255))
        inner.alpha_composite(bust, (0, 60 - bust.height))
        frame.paste(inner, (2, 2))
        frame.save(f'{ui}/portrait_{name}.png')
    return anims, FW, FH, PV


if __name__ == '__main__':
    out = sys.argv[1]
    names = sys.argv[2:] or ['hero'] + list(NPC)
    for n in names:
        if n == 'hero':
            anims, fw, fh, pv = hero()
            write_sheet(anims, fw, fh, pv, f'{out}/hero/hero'); print('hero')
        elif n in NPC:
            anims, fw, fh, pv = npc(n, f'{out}/ui')
            write_sheet(anims, fw, fh, pv, f'{out}/npc/{n}/{n}'); print(n)
