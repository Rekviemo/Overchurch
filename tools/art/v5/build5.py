"""Overchurch v5 bosses and enemies, pixelized from the concept pose sheets in art_src/concepts.

Each character: a pose sheet (2-4 key poses) -> shared palette -> pixel poses -> animations assembled from key poses
plus small procedural touches (breathing, glow, impact rings, pages, sound arcs, dissolve).
usage: py build5.py <assets/sprites> [names...]
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.append(os.path.join(os.path.dirname(HERE), 'v4'))
from px import key, split, pixelize2, palette_from, outline       # noqa: E402
from paint import flash, fade, dissolve, glow                       # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
CONC = os.path.join(ROOT, 'art_src', 'concepts')
T = math.tau


def clean(im, min_px=10):
    a = np.array(im)
    al = a[..., 3] > 0
    lab, n = ndimage.label(al)
    if n:
        sizes = ndimage.sum(al, lab, range(1, n + 1))
        for i, s in enumerate(sizes):
            if s < min_px: a[lab == i + 1, 3] = 0
    return Image.fromarray(a)


class Char:
    """Pose sheet -> pixel poses. anchors: source-x of the body centre on the ground for each pose."""
    def __init__(self, sheet, height, anchors, colors=20, sat=1.0, contrast=1.15, ref=0, drop_debris=False, ol=0.3):
        src = key(Image.open(os.path.join(CONC, sheet)))
        parts = split(src)
        if drop_debris: parts = parts
        self.src_parts = parts
        ref_h = parts[ref][1].height
        self.scale = sc = height / ref_h
        pal = palette_from([p for _, p, _ in parts], sc, colors, contrast=contrast, sat=sat)
        self.poses = []
        for (x0, p, (ox, oy)), ax in zip(parts, anchors):
            im = clean(outline(pixelize2(p, sc, pal, contrast=contrast, sat=sat), k=ol))
            # anchor: ground = bottom of the pose, x from source
            self.poses.append((im, ((ax - ox) * sc, im.height - 1)))
        self.offsets = [(ox, oy) for _, _, (ox, oy) in parts]

    def to_px(self, pose, sx, sy):
        """Source-sheet coordinates -> pixel coords inside the frame, given where the pose is placed."""
        ox, oy = self.offsets[pose]
        return ((sx - ox) * self.scale, (sy - oy) * self.scale)


def place(fw, fh, pivot, pose, dx=0, dy=0):
    im, (ax, ay) = pose
    f = Image.new('RGBA', (fw, fh), (0, 0, 0, 0))
    x, y = int(round(pivot[0] - ax + dx)), int(round(pivot[1] - ay + dy))
    f.paste(im, (x, y), im)
    return f, (x, y)


def breathe(im, split_y, dy=1):
    """Shift everything above split_y down by dy (a breath / bob without moving the feet)."""
    a = np.array(im); b = a.copy()
    if dy > 0:
        b[dy:split_y + dy] = a[0:split_y]; b[:dy] = 0
    return Image.fromarray(b)


def wobble(im, amp, phase, y0=0, y1=None, period=14.0):
    a = np.array(im); b = np.zeros_like(a)
    H = a.shape[0]; y1 = H if y1 is None else y1
    for y in range(H):
        s = int(round(amp * math.sin(phase + y / period * T))) if y0 <= y < y1 else 0
        b[y] = np.roll(a[y], s, axis=0)
    return Image.fromarray(b)


def write_sheet(anims, fw, fh, pivot, path):
    rows = list(anims.items())
    cols = max(len(fr) for _, (fr, _, _) in rows)
    sheet = Image.new('RGBA', (fw * cols, fh * len(rows)), (0, 0, 0, 0))
    meta = {'frame_w': fw, 'frame_h': fh, 'pivot': pivot, 'animations': {}}
    for r, (name, (frames, fps, loop)) in enumerate(rows):
        for c, f in enumerate(frames):
            sheet.paste(f, (c * fw, r * fh))
        meta['animations'][name] = {'row': r, 'frames': len(frames), 'fps': fps, 'loop': loop}
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sheet.save(path + '.png')
    with open(path + '.json', 'w', encoding='utf-8') as fh_:
        json.dump(meta, fh_, indent=2)


def pix_page(d, x, y, ang, s=1.0, light=True):
    c, sn = math.cos(ang), math.sin(ang)
    pts = [(-3, -2), (3, -2), (3, 2), (-3, 2)]
    pts = [(x + (px * c - py * sn * 0.6) * s, y + (px * sn + py * c) * s) for px, py in pts]
    d.polygon(pts, fill=(214, 202, 172, 255) if light else (150, 138, 116, 255), outline=(60, 50, 44, 255))
    d.point((x, y), fill=(90, 80, 74, 255))


def impact(im, x, y, k=0):
    d = ImageDraw.Draw(im)
    for j, c in enumerate(((236, 230, 214, 255), (170, 160, 140, 220), (110, 100, 96, 180))):
        r = 10 + j * 6 + k * 4
        d.arc([x - r, y - r * 0.45, x + r, y + r * 0.45], 180, 360, fill=c, width=1)
    for j in range(7):
        d.point((x - 12 + j * 4, y - 3 - (j * 5) % 7), fill=(156, 150, 140, 255))
    return im


# ============================================================ BELL WARDEN
def warden():
    C = Char('warden_poses.png', 104, [318, 690, 1035], colors=24, sat=1.05, contrast=1.15)
    FW, FH, PV = 176, 136, [80, 132]
    eye = [(444, 238), (721, 228), (1200, 318)]

    def fr(i, dx=0, dy=0, br=0, eye_k=1.0):
        f, (x, y) = place(FW, FH, PV, C.poses[i], dx, dy)
        if br: f = breathe(f, y + int(C.poses[i][0].height * 0.62), br)
        ex, ey = C.to_px(i, *eye[i])
        if eye_k:
            f = glow(f, x + ex, y + ey + br, 8, (255, 150, 60), 0.6 * eye_k)
            d = ImageDraw.Draw(f); c = (255, int(150 + 90 * eye_k), int(60 + 120 * eye_k), 255)
            d.point((x + ex, y + ey + br), fill=c); d.point((x + ex + 1, y + ey + br), fill=(255, 150, 60, 255))
        return f, (x, y)
    idle = [fr(0, br=b, eye_k=k)[0] for b, k in ((0, 1), (1, .8), (1, .6), (0, .9))]
    s3, (x3, y3) = fr(2)
    hx, hy = C.to_px(2, 1255, 670)
    strike = [fr(0)[0], fr(1)[0], fr(1, dy=-2)[0], impact(s3.copy(), x3 + hx, y3 + hy), impact(fr(2)[0], x3 + hx, y3 + hy, 1), fr(0, br=1)[0]]
    hurt = [flash(fr(0, dx=-3)[0]), fr(0, dx=-2, eye_k=0.3)[0]]
    death = [fr(2)[0], fr(2, dy=2, eye_k=.5)[0], dissolve(fr(2, dy=3, eye_k=.2)[0], 0.15, 1), dissolve(fr(2, dy=4, eye_k=0)[0], 0.35, 2),
             dissolve(fr(2, dy=5, eye_k=0)[0], 0.6, 3), dissolve(fr(2, dy=6, eye_k=0)[0], 0.85, 4)]
    return {'idle': (idle, 4, True), 'strike': (strike, 10, False), 'hurt': (hurt, 10, False), 'death': (death, 6, False)}, FW, FH, PV


# ============================================================ ARCHIVIST
def archivist():
    C = Char('archivist_poses.png', 96, [235, 625, 1065], colors=20, sat=1.0, contrast=1.12)
    FW, FH, PV = 144, 124, [64, 120]
    hand = C.to_px(1, 975, 160)

    def base(i, dx=0, dy=0, br=0):
        f, (x, y) = place(FW, FH, PV, C.poses[i], dx, dy)
        if br: f = breathe(f, y + int(C.poses[i][0].height * 0.55), br)
        return f, (x, y)

    def pages(f, t, r=30, n=5, spread=0.0, cy=60):
        d = ImageDraw.Draw(f)
        for k in range(n):
            a = t + k * T / n
            x = PV[0] + math.cos(a) * (r + spread * 30); y = cy + math.sin(a) * (r * 0.3 + spread * 12) - spread * 10
            pix_page(d, x, y, a * 0.7, 1.0, light=math.sin(a) > 0)
        return f
    idle = [pages(base(0, br=(0, 1, 1, 0)[k])[0], k * T / 16) for k in range(4)]
    talk = [base(0)[0], base(0, br=1)[0]]
    cast = []
    for k in range(6):
        f, (x, y) = base(1 if k else 0, br=0)
        if k >= 2:
            d = ImageDraw.Draw(f)
            for j in range(3 + k):
                a = j * 1.7 + k * 0.4
                pix_page(d, x + hand[0] + 6 + (k - 1) * 4 + j * 3 * math.cos(a), y + hand[1] - 4 + j * 2 * math.sin(a) - (k - 2) * 2, a, 1.0)
            f = glow(f, x + hand[0], y + hand[1], 10 + k * 2, (230, 222, 200), 0.35)
        cast.append(f)
    vanish = [dissolve(fade(pages(base(0)[0], k * 0.6, spread=k * 0.25, n=5 + k * 2), 1 - k * 0.12), k * 0.2, k) for k in range(5)]
    appear = list(reversed(vanish))
    hurt = [flash(base(0, dx=-3)[0]), base(0, dx=-2)[0]]
    death = [flash(base(0)[0], 0.4), base(2)[0], base(2, dy=1)[0], pages(base(2, dy=1)[0], 0.2, spread=0.6, n=6, cy=70),
             dissolve(pages(base(2, dy=2)[0], 0.5, spread=1.0, n=8, cy=72), 0.25, 1),
             dissolve(pages(base(2, dy=2)[0], 0.9, spread=1.4, n=10, cy=74), 0.55, 2),
             fade(dissolve(base(2, dy=2)[0], 0.8, 3), 0.6)]
    return {'idle': (idle, 4, True), 'talk': (talk, 4, True), 'cast': (cast, 10, False), 'vanish': (vanish, 10, False),
            'appear': (appear, 10, False), 'hurt': (hurt, 10, False), 'death': (death, 6, False)}, FW, FH, PV


# ============================================================ SINGER
def singer():
    C = Char('singer_poses.png', 84, [235, 630, 1075], colors=22, sat=1.7, contrast=1.1)
    FW, FH, PV = 112, 112, [52, 108]
    mouth = [(343, 175), (688, 135), None]

    def base(i, dx=0, dy=0, br=0):
        f, (x, y) = place(FW, FH, PV, C.poses[i], dx, dy)
        if br: f = breathe(f, y + int(C.poses[i][0].height * 0.5), br)
        return f, (x, y)

    def arcs(f, x, y, i, phase, n=3, rings=0):
        mx, my = C.to_px(i, *mouth[i]); mx += x + 2; my += y
        d = ImageDraw.Draw(f)
        for k in range(n):
            r = 5 + k * 6 + int(phase * 6) % 6
            d.arc([mx - r, my - r, mx + r, my + r], -40, 30, fill=(255, 236, 190, 210 - k * 55))
        for k in range(rings):
            r = 10 + k * 11
            d.ellipse([mx - r, my - r * 0.8, mx + r, my + r * 0.8], outline=(255, 236, 190, 190 - k * 45))
        return glow(f, mx, my, 8, (255, 230, 170), 0.25)
    idle = []
    for k in range(4):
        f, (x, y) = base(0, br=(0, 1, 1, 0)[k]); idle.append(arcs(f, x, y, 0, k / 4))
    sing = []
    for k in range(6):
        i = 0 if k == 0 else 1
        f, (x, y) = base(i); sing.append(arcs(f, x, y, i, k / 6, rings=max(0, k - 1)))
    hurt = [flash(base(0, dx=-3)[0]), base(0, dx=-2)[0]]
    death = [base(1)[0], base(0)[0], base(0, dy=2)[0], base(2)[0], base(2)[0], fade(base(2)[0], 0.5)]
    quiet = [base(0)[0], base(0, br=1)[0], base(0, dy=2)[0], base(2)[0], base(2)[0]]
    return {'idle': (idle, 4, True), 'sing': (sing, 10, False), 'hurt': (hurt, 10, False),
            'death': (death, 6, False), 'sit_quiet': (quiet, 4, False)}, FW, FH, PV


# ============================================================ regular foes (120x80, pivot [48,77])
FOE = {
    #            sheet                height  anchors (source x of the feet centre per pose)
    'acolyte': ('acolyte_poses.png', 58, [165, 455, 750, 1045], dict(colors=18, sat=1.1)),
    'drowned': ('drowned_poses.png', 54, [165, 470, 775, 1035], dict(colors=18, sat=1.0)),
    'bell_bearer': ('bell_bearer_poses.png', 60, None, dict(colors=20, sat=1.05)),
    'scribe': ('scribe_poses.png', 58, None, dict(colors=18, sat=1.1)),
}


def foe(name):
    sheet, h, anchors, kw = FOE[name]
    if anchors is None:   # auto: centre of the lowest rows of each pose
        src = key(Image.open(os.path.join(CONC, sheet))); parts = split(src)
        anchors = []
        for _, p, (ox, oy) in parts:
            al = np.array(p)[..., 3] > 0
            rows = al[int(p.height * 0.9):]
            xs = np.nonzero(rows.any(0))[0]
            anchors.append(ox + (xs.min() + xs.max()) / 2)
    C = Char(sheet, h, anchors, **kw)
    FW, FH, PV = 120, 80, [48, 77]

    def b(i, dx=0, dy=0, br=0):
        f, (x, y) = place(FW, FH, PV, C.poses[i], dx, dy)
        if br: f = breathe(f, y + int(C.poses[i][0].height * 0.6), br)
        return f
    walk = [b(0), b(0, br=1), b(1, dy=-1), b(1, br=1), b(0), b(0, br=1), b(1, dy=-1), b(1, br=1)]
    attack = [b(2), b(2, dx=-1), b(3, dx=2), b(3, dx=2)]
    hurt = [flash(b(0, dx=-2)), b(0, dx=-2)]
    death = [flash(b(0), 0.5), dissolve(b(0, dy=1), 0.2, 1), dissolve(b(0, dy=2), 0.45, 2), dissolve(b(0, dy=3), 0.7, 3), dissolve(b(0, dy=3), 0.92, 4)]
    return {'walk': (walk, 9 if name != 'scribe' else 8, True), 'attack': (attack, 10, False), 'hurt': (hurt, 10, False),
            'death': (death, 8, False)}, FW, FH, PV


# ============================================================ small fliers from the enemy concept sheet
def fliers():
    src = key(Image.open(os.path.join(CONC, 'fliers.png')))
    parts = split(src)
    wisp_p, swirl_p = parts[0][1], parts[1][1]
    out = {}
    pal = palette_from([wisp_p], 29 / wisp_p.height, 14, sat=1.1)
    w = clean(outline(pixelize2(wisp_p, 29 / wisp_p.height, pal, sat=1.1), k=0.3), 4)

    def wf(t, fl=False, burst=0.0):
        f = Image.new('RGBA', (32, 32)); y = 1 + int(round(1.0 * math.sin(t)))
        f.paste(w, (16 - w.width // 2, y), w)
        f = wobble(f, 1, t * 2, 0, y + 9, period=9)
        f = glow(f, 16, y + 4, 12, (227, 154, 69), 0.3 + 0.1 * math.sin(t * 3))
        if fl: f = flash(f)
        if burst:
            f = fade(f, 1 - burst); d = ImageDraw.Draw(f)
            for k in range(8):
                a = k * T / 8; r = 4 + burst * 12
                d.point((16 + r * math.cos(a), 16 + r * math.sin(a)), fill=(244, 197, 106, 255))
        return f
    out['candle_wisp'] = ({'fly': ([wf(k * T / 6) for k in range(6)], 8, True),
                           'attack': ([wf(0), wf(0.5), wf(1.0), wf(1.5)], 10, False),
                           'hurt': ([wf(0, fl=True), wf(0)], 10, False),
                           'death': ([wf(0, burst=k / 5) for k in range(5)], 10, False)}, 32, 32, [16, 16])
    sc = 44 / swirl_p.height
    pal = palette_from([swirl_p], sc, 14)
    s = clean(outline(pixelize2(swirl_p, sc, pal), k=0.3), 4)
    so = parts[1][2]
    eyes = [((ex - so[0]) * sc, (ey - so[1]) * sc) for ex, ey in ((918, 345), (962, 345))]

    def sf(t, fl=False, scatter=0.0):
        f = Image.new('RGBA', (48, 48)); px0, py0 = 24 - s.width // 2, 46 - s.height + int(round(math.sin(t)))
        f.paste(s, (px0, py0), s)
        if scatter < 0.5:
            dd = ImageDraw.Draw(f)
            for ex, ey in eyes:
                dd.point((px0 + ex, py0 + ey), fill=(226, 250, 214, 255)); dd.point((px0 + ex + 1, py0 + ey), fill=(170, 210, 170, 255))
            f = glow(f, px0 + (eyes[0][0] + eyes[1][0]) / 2, py0 + eyes[0][1], 7, (190, 240, 200), 0.3)
        f = wobble(f, 2, t, period=16)
        if scatter:
            f = dissolve(f, scatter * 0.9, int(scatter * 10))
            d = ImageDraw.Draw(f)
            for k in range(6):
                a = k * T / 6 + t; r = 8 + scatter * 16
                pix_page(d, 24 + r * math.cos(a), 24 + r * math.sin(a) * 0.6, a, 0.8)
        if fl: f = flash(f)
        return f
    out['page_swirl'] = ({'fly': ([sf(k * T / 8) for k in range(8)], 10, True),
                          'hurt': ([sf(0, fl=True), sf(0.3)], 10, False),
                          'death': ([sf(k * 0.4, scatter=(k + 1) / 6) for k in range(6)], 12, False)}, 48, 48, [24, 24])
    return out


# ============================================================ dialogue portraits (64x64, kept frame + backdrop)
BUSTS = {'bell_warden': ('warden_poses.png', (290, 70, 550, 330)),
         'archivist': ('archivist_poses.png', (190, 80, 410, 300)),
         'singer': ('singer_poses.png', (230, 75, 410, 255))}


def portraits(ui):
    for name, (sheet, box) in BUSTS.items():
        old = Image.open(f'{ui}/portrait_{name}.png').convert('RGBA')
        src = key(Image.open(os.path.join(CONC, sheet))).crop(box)
        sc = 60 / src.width
        pal = palette_from([src], sc, 24, sat=1.2)
        bust = clean(outline(pixelize2(src, sc, pal, sat=1.2), k=0.3), 4)
        frame = old.copy()
        inner = Image.new('RGBA', (60, 60), (22, 33, 50, 255))
        g = ImageDraw.Draw(inner)
        for yy in range(60):   # soft vertical backdrop gradient
            c = int(14 + yy * 0.25)
            g.line([(0, yy), (59, yy)], fill=(c, c + 9, c + 22, 255))
        inner.alpha_composite(bust, (0, 60 - bust.height))
        frame.paste(inner, (2, 2))
        frame.save(f'{ui}/portrait_{name}.png')


BUILD = {'bell_warden': warden, 'archivist': archivist, 'singer': singer}

if __name__ == '__main__':
    out = sys.argv[1]
    names = sys.argv[2:] or list(BUILD) + list(FOE) + ['fliers', 'portraits']
    for n in names:
        if n == 'portraits':
            portraits(f'{out}/ui'); print('portraits'); continue
        if n == 'fliers':
            for k, (anims, fw, fh, pv) in fliers().items():
                write_sheet(anims, fw, fh, pv, f'{out}/enemies/{k}/{k}'); print(k)
            continue
        anims, fw, fh, pv = BUILD[n]() if n in BUILD else foe(n)
        write_sheet(anims, fw, fh, pv, f'{out}/enemies/{n}/{n}'); print(n)
