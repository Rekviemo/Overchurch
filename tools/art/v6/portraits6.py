"""Overchurch v6 dialogue portraits for the hero and the bosses: separate Gemini busts in the Recraft style
(art_src/concepts/pt_<name>.png) -> 58 px pixel bust with its own palette -> faces finished by hand (eyes, mouths,
glints, ember) -> pasted over the dark gradient inside the gold dialogue frame.
usage: py portraits6.py <assets/sprites> [--cut capture_dir] [--preview dir]"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'v5')); sys.path.append(os.path.join(os.path.dirname(HERE), 'v4'))
from px import key, pixelize2, palette_from, outline   # noqa
from build5 import clean, CONC                          # noqa

# capture -> names left to right (each capture is one row of a 2x2 sheet)
CUTS = {'A_top': ['traveler', 'threshold'], 'A_bot': ['bell_warden', 'singer'], 'B_top': ['archivist', 'hookman'],
        'B_bot': ['binder', 'pendulum'], 'C_top': ['ringer_elder', 'ringer_younger'], 'C_bot': ['ringers', 'nameless']}
NAMES = [n for v in CUTS.values() for n in v]
INNER = 60


def cut(cap_dir):
    """Split each capture into its busts; parts of the other row clipped by the capture edge are dropped."""
    for cap, names in CUTS.items():
        im = key(Image.open(os.path.join(cap_dir, cap + '.png')))
        al = np.array(im)[..., 3] > 0
        lab, n = ndimage.label(ndimage.binary_dilation(al, iterations=4))
        objs = ndimage.find_objects(lab)
        keep = []
        for i, sl in enumerate(objs):
            h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
            if h * w < 150 * 150: continue
            if cap.endswith('top') and sl[0].stop >= al.shape[0] - 2: continue
            if cap.endswith('bot') and sl[0].start <= 2: continue
            keep.append((sl[1].start, i + 1, sl))
        keep.sort()
        assert len(keep) == len(names), (cap, len(keep))
        for (x, li, sl), name in zip(keep, names):
            a = np.array(im); a[lab != li, 3] = 0
            Image.fromarray(a).crop((sl[1].start, sl[0].start, sl[1].stop, sl[0].stop)).save(os.path.join(CONC, f'pt_{name}.png'))
            print('cut', name, sl[1].stop - sl[1].start, sl[0].stop - sl[0].start)


def pad(im, p):
    o = Image.new('RGBA', (im.width + 2 * p, im.height + 2 * p)); o.alpha_composite(im, (p, p)); return o


def bust(name, size=58, ncol=22):
    src = Image.open(os.path.join(CONC, f'pt_{name}.png')).convert('RGBA')
    s = size / max(src.width, src.height)
    p = 24
    b = pixelize2(pad(src, p), s, palette_from([src], s, ncol, ss=4), ss=4, contrast=1.1)
    b = clean(outline(b, k=0.2), 4)
    q = round(p * s)
    b = b.crop((q, q, b.width - q, b.height - q))
    return keep_lines(src, b)


def keep_lines(src, b, thr=0.2):
    """Pixelizing by majority vote drops thin ink (eyes, brows, mouths). Put it back: where the concept has enough
    dark ink under a light interior pixel, that pixel takes a darkened tone of its own colour."""
    a = np.array(src).astype(np.float32)
    ink = ((a[..., :3].mean(axis=2) < 75) & (a[..., 3] > 0)).astype(np.float32) * 255
    frac = np.array(Image.fromarray(ink.astype(np.uint8)).resize(b.size, Image.BOX)).astype(np.float32) / 255
    o = np.array(b).astype(np.int32)
    lum = o[..., :3].mean(axis=2)
    light = (lum > 110) & (o[..., 3] > 0)
    nb = ndimage.convolve(light.astype(int), np.ones((3, 3)), mode='constant')
    m = light & (nb >= 7) & (frac > thr)
    o[m, :3] = (o[m, :3] * 0.32).astype(np.int32) + 6
    return Image.fromarray(o.astype(np.uint8))


# hand finishing: per portrait, pixels (x, y) in the 58 px bust -> colour
D = (24, 18, 22, 255)


def finish(name, b):
    b = b.copy()
    if name in FIX: FIX[name](b, b.load())
    return b


def sh(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (255,)


def put(px, pts, c):
    for x, y in pts: px[x, y] = c


def stamp(px, rows, cols, x0, y0):
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch in cols: px[x0 + i, y0 + j] = cols[ch]


def f_traveler(b, px):
    skin = px[38, 25]
    put(px, [(42, 21), (42, 22), (42, 23), (42, 24), (37, 28)], skin)          # ink streak of the hood edge off the cheek
    put(px, [(37, 21), (38, 21), (42, 21), (43, 21)], (74, 50, 40, 255))        # brows
    put(px, [(38, 22), (43, 22)], D)                                            # eyes
    px[37, 22] = (226, 214, 200, 255)                                           # white of the near eye
    put(px, [(37, 23), (38, 23), (43, 23)], sh(skin, 0.86))                     # lower lids
    put(px, [(44, 25), (43, 26)], sh(skin, 0.72))                               # nose shadow
    put(px, [(39, 29), (40, 29)], sh(skin, 0.55)); px[41, 29] = sh(skin, 0.75)  # mouth, a thin set line
    put(px, [(x, 20) for x in range(35, 44) if px[x, 20][3] and sum(px[x, 20][:3]) > 330], sh(skin, 0.78))  # hood shadow


def f_traveler_hidden(b, px):
    """The author's rule: the Traveler's face stays fully in the shadow of the hood. Only a dim rim of the jaw
    and chin catches light, below the shadow line."""
    skin = [(x, y) for y in range(b.height) for x in range(b.width)
            if px[x, y][3] and px[x, y][0] > 120 and px[x, y][0] > px[x, y][2] + 25 and y < 36]
    if not skin: return
    y0 = min(y for _, y in skin); y1 = max(y for _, y in skin)
    xa = min(x for x, _ in skin) - 1; xb = max(x for x, _ in skin) + 1
    for y in range(y0 - 7, min(b.height, y1 + 6)):          # hair under the hood and the neck go dark too
        for x in range(xa, xb + 1):
            c = px[x, y]
            if c[3] and c[0] > c[1] + 8 and c[1] > c[0] * 0.5 and (x, y) not in skin: px[x, y] = (24, 19, 22, 255)
    for x, y in skin:
        t = (y - y0) / max(1, y1 - y0)
        lit = t > 0.82 and (px[x + 1, y][3] == 0 or sum(px[x + 1, y][:3]) < 200 or sum(px[x, y + 1][:3]) < 200)
        px[x, y] = (58, 44, 42, 255) if lit else ((30, 24, 27, 255) if t > 0.45 else (20, 16, 19, 255))


def f_threshold(b, px):
    rim, white, lid = (92, 96, 108, 255), (248, 248, 252, 255), (176, 178, 186, 255)
    for ex in (37, 42):                                                         # empty white eyes in grey sockets
        put(px, [(ex - 1, 18), (ex, 18), (ex + 1, 18), (ex + 2, 18)], rim)
        px[ex - 1, 19] = rim; px[ex, 19] = white; px[ex + 1, 19] = white; px[ex + 2, 19] = sh(rim, 1.4)
        put(px, [(ex, 20), (ex + 1, 20)], lid)
    put(px, [(44, 22), (44, 23)], (206, 208, 214, 255))                         # nose
    put(px, [(39, 27), (40, 27), (41, 27)], (140, 142, 150, 255))               # mouth


def f_bell_warden(b, px):
    stamp(px, ['.oo.', 'oyyo', 'yWWy', 'oyyo', '.oo.'], {'o': (196, 96, 40, 255), 'y': (255, 178, 80, 255), 'W': (255, 238, 180, 255)}, 35, 33)


def f_nameless(b, px):
    coat = px[40, 47]
    for y in range(38, 54):
        for x in range(42, b.width):
            c = px[x, y]
            if c[3] and sum(c[:3]) / 3 > 105: px[x, y] = coat if x <= 50 else (0, 0, 0, 0)
    d, G, Y, W = (52, 40, 30, 255), (236, 170, 74, 255), (255, 214, 120, 255), (255, 248, 216, 255)
    rows = ['....d....', '...d.d...', '..ddddd..', '.ddddddd.', '.dGGGGGd.', '.dGYYYGd.', '.dGYWYGd.',
            '.dGYWYGd.', '.dGYYYGd.', '.dGGGGGd.', '.ddddddd.', '..ddddd..']
    x0, y0 = 43, 38
    for j in range(-2, len(rows) + 2):                                          # warm glow on the coat around it
        for i in range(-2, 11):
            x, y = x0 + i, y0 + j
            if 0 <= x < b.width and 0 <= y < b.height and px[x, y][3]:
                c = px[x, y]; px[x, y] = tuple(int(c[k] * 0.6 + (210, 150, 70)[k] * 0.4) for k in range(3)) + (255,)
    stamp(px, rows, {'d': d, 'G': G, 'Y': Y, 'W': W}, x0, y0)


FIX = {'traveler': f_traveler_hidden, 'threshold': f_threshold, 'bell_warden': f_bell_warden, 'nameless': f_nameless}


def frame_for(name, ui):
    f = os.path.join(ui, f'portrait_{name}.png')
    return Image.open(f if os.path.exists(f) else os.path.join(ui, 'portrait_traveler.png')).convert('RGBA')


def compose(name, ui):
    b = finish(name, bust(name))
    inner = Image.new('RGBA', (INNER, INNER)); g = ImageDraw.Draw(inner)
    for yy in range(INNER):
        c = int(14 + yy * 0.25); g.line([(0, yy), (INNER - 1, yy)], fill=(c, c + 9, c + 22, 255))
    inner.alpha_composite(b, ((INNER - b.width) // 2, INNER - b.height))
    fr = frame_for(name, ui); fr.paste(inner, (2, 2))
    return fr, b


if __name__ == '__main__':
    out = sys.argv[1]; ui = os.path.join(out, 'ui')
    if '--cut' in sys.argv: cut(sys.argv[sys.argv.index('--cut') + 1])
    prev = sys.argv[sys.argv.index('--preview') + 1] if '--preview' in sys.argv else None
    res = {n: compose(n, ui) for n in NAMES}
    if prev:
        os.makedirs(prev, exist_ok=True)
        for n, (fr, b) in res.items(): b.save(os.path.join(prev, f'b_{n}.png')); fr.save(os.path.join(prev, f'p_{n}.png'))
    else:
        for n, (fr, b) in res.items(): fr.save(os.path.join(ui, f'portrait_{n}.png')); print('portrait', n)
