"""Overchurch v6 NPCs: Gemini concept in the Recraft style (art_src/concepts/rc_<name>.png: stand, walk A, walk B)
-> pixelized base poses -> hand-finished pixels (face, eye, mouth, hands, props) -> animations with drawn in-betweens
(blink, talking mouth and nod, passing pose and bob in the walk).
usage: py npc6.py <assets/sprites> <name>... [--preview dir]"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'v5')); sys.path.append(os.path.join(os.path.dirname(HERE), 'v4'))
from px import key, split, pixelize2, palette_from, outline, despeckle   # noqa
from build5 import clean, place, write_sheet, CONC                       # noqa

OL = (25, 20, 23, 255)
EYE = (30, 22, 28, 255)
# name: standing height in px, hand-finish options
SPEC = {'tessa': dict(h=56, lantern=True, hair=True, nose=True), 'abbot': dict(h=58), 'court_guard': dict(h=66), 'gash': dict(h=54),
        'ivel': dict(h=56), 'keeper': dict(h=54), 'noema': dict(h=55, candle=True), 'vedran': dict(h=56), 'villager_child': dict(h=42),
        'villager_woman': dict(h=54), 'villager_old': dict(h=52)}


def strip_ground(im):
    """Erase a drawn ground line: dark pixels on rows with a long run that has nothing just above it."""
    a = np.array(im.convert('RGB')).astype(int)
    ink = a.min(axis=2) < 200
    for y in range(a.shape[0]):
        if ink[y].sum() > a.shape[1] * 0.35:
            for yy in range(max(0, y - 2), min(a.shape[0], y + 3)):
                above = ink[max(0, yy - 4):max(0, yy - 2)].any(axis=0)
                a[yy, ink[yy] & ~above] = 255
    return Image.fromarray(a.astype(np.uint8))


def pad(im, p=12):
    o = Image.new('RGBA', (im.width + 2 * p, im.height + 2 * p)); o.paste(im, (p, p)); return o


def crop(im):
    return im.crop(im.getbbox())


def base_poses(name):
    src = key(strip_ground(Image.open(os.path.join(CONC, f'rc_{name}.png'))))
    parts = sorted([p for p in split(src) if p[1].height > 100], key=lambda p: p[0])[:3]
    sc = SPEC[name]['h'] / max(p.height for _, p, _ in parts)
    imgs = [pad(p) for _, p, _ in parts]
    pal = palette_from(imgs, sc, 16)
    return [crop(despeckle(clean(outline(pixelize2(p, sc, pal, ss=4), k=0.2)), 1)) for p in imgs]


# ------------------------------------------------------------ hand-finish helpers
def is_skin(a):
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    return (a[..., 3] > 0) & (r > 175) & (b > 115) & (r >= g) & (g >= b) & (r - b > 20) & (r - b < 85) & (g - b < 45) & ~(g > 240)


def shade(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c[:3]) + (255,)


def face_box(im):
    a = np.array(im); s = is_skin(a); s[int(im.height * 0.3):] = False
    ys, xs = np.nonzero(s)
    return xs.min(), ys.min(), xs.max(), ys.max()


def finish_head(im, hair=False, nose=False):
    """Hood top rounded, face drawn pixel by pixel: eye, brow line, nose tip, mouth. Returns image and face anchors."""
    im = pad(im, 3)
    a = np.array(im)
    w = (a[..., 3] > 0) & (a[..., :3].min(axis=2) > 235); w[int(im.height * 0.3):] = False
    a[w] = 0; im = Image.fromarray(a)
    x0, y0, x1, y1 = face_box(im)
    skin = tuple(int(v) for v in np.median(a[is_skin(a)][:, :3], axis=0)) + (255,)
    fw, fh = x1 - x0 + 1, y1 - y0 + 1
    ex, ey = x1 - max(1, round(fw * 0.3)), y0 + max(1, round(fh * 0.35))
    my = min(y1 - 1, ey + max(2, round(fh * 0.35)))
    d = ImageDraw.Draw(im)
    # clean the face to one flat tone with a cheek shadow toward the hood, then draw the features
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if is_skin(a[y:y + 1, x:x + 1])[0, 0]: im.putpixel((x, y), skin)
    HAIR = (92, 60, 46, 255)
    b = np.array(im)
    if not hair: b[:] = 0
    for y in range(y0, y0 + max(2, fh // 2)):        # hair: a strand along the hood edge and a fringe on top
        xs = np.nonzero(is_skin(b[y:y + 1])[0])[0]
        if len(xs): im.putpixel((int(xs.min()), y), HAIR)
    xs = np.nonzero(is_skin(b[y0:y0 + 1])[0])[0]
    for x in xs[:max(1, len(xs) - 2)]: im.putpixel((int(x), y0), HAIR)
    im.putpixel((ex, ey), EYE)
    im.putpixel((ex, ey - 1), shade(skin, 0.78))            # brow
    im.putpixel((ex - 1, ey - 1), shade(skin, 0.78))
    # nose tip: one skin pixel past the profile, closed by the outline
    if nose and x1 + 2 < im.width:
        im.putpixel((x1 + 1, ey + 1), skin); im.putpixel((x1 + 2, ey + 1), OL)
        if im.getpixel((x1 + 1, ey + 2))[3] == 0: im.putpixel((x1 + 1, ey + 2), OL)
    im.putpixel((x1 - 1, my), shade(skin, 0.72))            # closed mouth
    bb = im.getbbox(); im = im.crop((bb[0], 0, bb[2], im.height)).crop((0, bb[1], bb[2] - bb[0], im.height))
    return im, dict(eye=(ex - bb[0], ey - bb[1]), mouth=(x1 - 1 - bb[0], my - bb[1]), skin=skin)


def finish_hands(im):
    """Each hand blob below the head: flat skin, darker knuckle row underneath, 1px outline kept."""
    a = np.array(im); s = is_skin(a); s[:int(im.height * 0.3)] = False
    if not s.any(): return im
    skin = tuple(int(v) for v in np.median(a[s][:, :3], axis=0)) + (255,)
    from scipy import ndimage
    lab, n = ndimage.label(s)
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lab == i)
        for x, y in zip(xs, ys): im.putpixel((int(x), int(y)), skin)
        for x in range(xs.min(), xs.max() + 1):
            col = ys[xs == x]
            if len(col) > 1: im.putpixel((int(x), int(col.max())), shade(skin, 0.8))
    return im


LANTERN = ["..ooo..",
           "..o.o..",
           ".ooooo.",
           ".obybo.",
           ".oyWyo.",
           ".oyWyo.",
           ".obybo.",
           ".ooooo.",
           "..ooo.."]
LCOL = {'o': (58, 38, 26, 255), 'b': (150, 106, 52, 255), 'y': (255, 206, 110, 255), 'W': (255, 246, 200, 255)}


def stamp(im, rows, cols, x, y):
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch in cols and 0 <= x + i < im.width and 0 <= y + j < im.height: im.putpixel((x + i, y + j), cols[ch])


def front_hand(im):
    a = np.array(im); s = is_skin(a); s[:int(im.height * 0.3)] = False
    from scipy import ndimage
    lab, n = ndimage.label(s)
    best = None
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lab == i)
        if best is None or xs.mean() > best[0]: best = (xs.mean(), xs.min(), xs.max(), ys.max())
    return best


def finish_lantern(im):
    """Erase the AI lantern (its glow-white glass and brass) and hang one hand-drawn lantern from the front hand,
    identical in every pose."""
    a = np.array(im).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    glassy = (a[..., 3] > 0) & (r > 225) & (g > 200) & ~is_skin(a.astype(np.uint8))
    glassy[:int(im.height * 0.3)] = False
    ys, xs = np.nonzero(glassy)
    out = a.copy()
    if len(xs):
        # fill erased pixels with the apron colour where they sit inside the body, else clear them with their rim
        body = (163, 128, 69)
        for x, y in zip(xs, ys):
            inside = a[y, max(0, x - 3):x, 3].all() and x + 1 < a.shape[1] and (a[y, x + 1:min(a.shape[1], x + 4), 3] > 0).sum() >= 2
            out[y, x] = list(body) + [255] if inside else [0, 0, 0, 0]
        for x, y in zip(xs, ys):                       # clear the outline ring left outside the body
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < a.shape[1] and 0 <= yy < a.shape[0] and out[yy, xx, 3] and out[yy, xx, :3].max() < 60:
                        nb = out[max(0, yy - 1):yy + 2, max(0, xx - 1):xx + 2, 3]
                        if (nb == 0).sum() >= 3: out[yy, xx] = [0, 0, 0, 0]
    im = Image.fromarray(out.astype(np.uint8))
    h = front_hand(im)
    if h is None: return im, None
    cx = int(round((h[1] + h[2]) / 2)); top = h[3]
    W = max(im.width, cx + 5); o = Image.new('RGBA', (W, im.height)); o.alpha_composite(im)
    stamp(o, LANTERN, LCOL, cx - 3, top)
    return o, (cx, top + 5)


def glow(f, c, r=5, k=0.22):
    if c is None: return f
    g = Image.new('RGBA', f.size); d = ImageDraw.Draw(g)
    for i in range(r, 0, -1):
        al = int(255 * k * (1 - i / (r + 1)))
        d.ellipse([c[0] - i, c[1] - i, c[0] + i, c[1] + i], fill=(255, 190, 90, al))
    o = Image.alpha_composite(f, g); a = np.array(o); a[np.array(f)[..., 3] == 0] = np.array(g)[np.array(f)[..., 3] == 0]
    return Image.fromarray(a)


def hips(im):
    """Row where the legs begin: lowest row whose width is still the full skirt/apron."""
    return int(im.height * 0.72)


def passing(walk, stand):
    """In-between: upper body of the walk pose over the stand pose's legs (feet together), drawn as one frame."""
    hy = hips(walk)
    o = Image.new('RGBA', (max(walk.width, stand.width) + 4, walk.height))
    sx = (np.median(np.nonzero(np.array(walk)[hy - 4, :, 3])[0]) - np.median(np.nonzero(np.array(stand)[hips(stand) - 4, :, 3])[0]))
    o.alpha_composite(stand.crop((0, hips(stand) - 2, stand.width, stand.height)), (int(round(sx)) + 2, walk.height - (stand.height - hips(stand) + 2)))
    o.alpha_composite(walk.crop((0, 0, walk.width, hy)), (2, 0))
    return crop(o)


def anchor(im):
    al = np.array(im)[..., 3] > 0
    band = al[int(im.height * 0.5):int(im.height * 0.85)]
    return (float(np.median(np.nonzero(band)[1])), im.height - 1)


def portrait(name, ui):
    """Dialogue portrait: head and shoulders of the concept's standing pose, pixelized at 60 px, eye sharpened by hand."""
    src = key(strip_ground(Image.open(os.path.join(CONC, f'rc_{name}.png'))))
    _, p0, _ = sorted([p for p in split(src) if p[1].height > 100], key=lambda p: p[0])[0]
    a = np.array(p0); s = is_skin(a); s[int(p0.height * 0.3):] = False
    ys, xs = np.nonzero(s); cx, cy = int(xs.mean()), int(ys.mean())
    w = int(p0.height * 0.36)
    box = (cx - w // 2 - w // 8, cy - int(w * 0.42), cx + w // 2 - w // 8, cy - int(w * 0.42) + w)
    bust_src = Image.new('RGBA', (box[2] - box[0], box[3] - box[1])); bust_src.alpha_composite(p0.crop(box))
    s2 = 58 / bust_src.width
    bust = clean(outline(pixelize2(pad(bust_src, 20), s2, palette_from([bust_src], s2, 18), ss=4), k=0.2), 4)
    q = round(20 * s2); bust = bust.crop((q, q, bust.width - q, bust.height - q))
    frame = Image.open(f'{ui}/portrait_{name}.png').convert('RGBA')
    inner = Image.new('RGBA', (60, 60)); g = ImageDraw.Draw(inner)
    for yy in range(60):
        c = int(14 + yy * 0.25); g.line([(0, yy), (59, yy)], fill=(c, c + 9, c + 22, 255))
    inner.alpha_composite(bust, (1, 60 - bust.height))
    frame.paste(inner, (2, 2))
    return frame


def build(name):
    sp = SPEC[name]
    poses = base_poses(name)
    fin, faces, lamps = [], [], []
    for p in poses:
        p, fc = finish_head(p, sp.get('hair'), sp.get('nose')); p = finish_hands(p)
        lc = None
        if sp.get('lantern'): p, lc = finish_lantern(p)
        if sp.get('candle'):          # a hand-drawn candle flame standing in her cupped front hand
            h = front_hand(p)
            if h: stamp(p, ['.y.', 'yWy', '.y.', '.c.'], {'y': (255, 196, 90, 255), 'W': (255, 248, 214, 255), 'c': (236, 224, 196, 255)}, int((h[1] + h[2]) / 2) - 1, int(h[3]) - 6)
        fin.append(p); faces.append(fc); lamps.append(lc)
    stand, wa, wb = fin
    fs = faces[0]

    def blink(p, fc):
        q = p.copy(); ex, ey = fc['eye']; q.putpixel((ex, ey), shade(fc['skin'], 0.7)); q.putpixel((ex - 1, ey), shade(fc['skin'], 0.82)); return q

    def mouth_open(p, fc):
        q = p.copy(); mx, my = fc['mouth']; q.putpixel((mx, my), EYE); q.putpixel((mx, my + 1), shade(fc['skin'], 0.6)); return q

    def nod(p, fc, dy=1):
        """Head-only nod: everything above the chin shifts down 1 px (the hood folds into the shoulders)."""
        cy = fc['mouth'][1] + 2
        q = Image.new('RGBA', p.size); q.alpha_composite(p.crop((0, cy, p.width, p.height)), (0, cy))
        q.alpha_composite(p.crop((0, 0, p.width, cy)), (0, dy)); return q

    def breathe(p, fc):
        """Shoulders and head drop 1 px, feet stay."""
        cy = fc['mouth'][1] + 6
        q = Image.new('RGBA', p.size); q.alpha_composite(p.crop((0, cy, p.width, p.height)), (0, cy))
        q.alpha_composite(p.crop((0, 0, p.width, cy)), (0, 1)); return q

    pa = passing(wa, stand); pb = passing(wb, stand)
    FW, FH, PV = 64, 72, [30, 70]

    def b(p, dy=0, lamp=None):
        f, _ = place(FW, FH, PV, (p, anchor(p)), 0, dy)
        if sp.get('lantern') or sp.get('candle'):
            al = np.array(f)[..., 3] > 0
            a = np.array(f).astype(int); m = al & (a[..., 0] > 250) & (a[..., 1] > 240) & (a[..., 2] > 180)
            if m.any():
                ys, xs = np.nonzero(m); f = glow(f, (xs.mean(), ys.mean()))
        return f
    sb = breathe(stand, fs)
    anims = {
        'idle': ([b(stand), b(stand), b(sb), b(sb), b(stand), b(blink(stand, fs))], 4, True),
        'talk': ([b(stand), b(mouth_open(stand, fs)), b(nod(mouth_open(stand, fs), fs)), b(stand)], 6, True),
        'walk': ([b(wa), b(wa, 1), b(pa, -1), b(pa, -1), b(wb), b(wb, 1), b(pb, -1), b(pb, -1)], 9, True),
    }
    if name == 'noema':      # her light leaves her hand after the archive: same pose, candle and glow erased
        a = np.array(stand).astype(int)
        m = (a[..., 3] > 0) & (a[..., 0] > 225) & (a[..., 1] > 180) & ~is_skin(a.astype(np.uint8))
        m[:int(stand.height * 0.3)] = False
        q = np.array(stand); q[m] = 0
        dark = Image.fromarray(q)
        anims = {'idle': anims['idle'], 'talk': anims['talk'],
                 'idle_pages': ([b(dark), b(dark), b(breathe(dark, fs)), b(breathe(dark, fs)), b(dark), b(blink(dark, fs))], 4, True),
                 'walk': anims['walk']}
    if name == 'ivel':       # after the seal of Time she holds the orange bell shard instead of the shears
        h = front_hand(stand)
        sh = stand.copy(); d = ImageDraw.Draw(sh)
        if h:
            ix, iy = int(h[2]) + 1, int(h[3]) - 2
            d.polygon([(ix - 1, iy + 3), (ix + 4, iy + 3), (ix + 1, iy - 3)], fill=(226, 150, 52, 255), outline=(70, 36, 20, 255))
            d.point([(ix + 1, iy - 1), (ix + 1, iy)], fill=(255, 214, 140, 255))
        anims = {'idle': anims['idle'], 'talk': anims['talk'],
                 'idle_after': ([b(sh), b(sh), b(breathe(sh, fs)), b(breathe(sh, fs)), b(sh), b(blink(sh, fs))], 4, True),
                 'walk': anims['walk']}
    return anims, FW, FH, PV


if __name__ == '__main__':
    out = sys.argv[1]
    prev = sys.argv[sys.argv.index('--preview') + 1] if '--preview' in sys.argv else None
    for n in [a for a in sys.argv[2:] if a in SPEC]:
        anims, fw, fh, pv = build(n)
        if prev:
            rows = list(anims.values()); W = max(len(r[0]) for r in rows)
            o = Image.new('RGBA', (W * fw, len(rows) * fh), (58, 60, 70, 255))
            for j, (fr, _, _) in enumerate(rows):
                for i, f in enumerate(fr): o.alpha_composite(f, (i * fw, j * fh))
            o.resize((o.width * 4, o.height * 4), Image.NEAREST).save(f'{prev}/{n}_sheet.png')
            portrait(n, f'{out}/ui').resize((256, 256), Image.NEAREST).save(f'{prev}/{n}_portrait.png')
            fr = anims['walk'][0] + anims['idle'][0]
            fr[0].save(f'{prev}/{n}_walk.gif', save_all=True, append_images=fr[1:8], duration=110, loop=0, disposal=2)
        else:
            write_sheet(anims, fw, fh, pv, f'{out}/npc/{n}/{n}')
            portrait(n, f'{out}/ui').save(f'{out}/ui/portrait_{n}.png'); print(n)
