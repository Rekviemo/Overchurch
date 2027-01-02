"""Pixelize a bell-warden concept sheet (3 poses: idle, raised, slam) into Overchurch style + animations.
usage: py pxboss.py <concept.png> <out_prefix> [figure_height]"""
import os, sys, math
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, REPO + '/v5'); sys.path.append(REPO + '/v4')
from px import key, split, pixelize2, palette_from, outline, despeckle, calm   # noqa
from paint import flash, dissolve, glow                                     # noqa
from build5 import clean, breathe, impact                                   # noqa

src_path, out = sys.argv[1], sys.argv[2]
HEIGHT = int(sys.argv[3]) if len(sys.argv) > 3 else 130   # tallest pose (incl. chains) in game px
COLORS = 18

src = key(Image.open(src_path).convert('RGB'))
_a = np.array(src); _w = (_a[..., :3].min(axis=2) > 232); _a[_w, 3] = 0; _a[:3, :, 3] = 0; src = Image.fromarray(_a)
parts = [p for p in split(src) if p[1].height > 150]
parts = sorted(parts, key=lambda p: p[0])[:3]
ref_h = max(p[1].height for p in parts)
sc = HEIGHT / ref_h
imgs = [calm(p, max(3, int(0.9 / sc) | 1)) for _, p, _ in parts]
pal = palette_from(imgs, sc, COLORS, contrast=1.08)
pal = np.vstack([pal, [[255, 150, 60], [214, 96, 34], [120, 46, 24]]])   # keep the ember glow inside the bell
poses = []
for (_, p0, (ox, oy)), p in zip(parts, imgs):
    im = despeckle(clean(outline(pixelize2(p, sc, pal, ss=4, contrast=1.08), k=0.2)), 1)
    a = np.array(p0)
    al = a[..., 3] > 0
    ys, xs = np.nonzero(al)
    band = al[int(p0.height * 0.75):]
    ax = float(np.median(np.nonzero(band)[1]))
    # ember glow: most saturated orange pixels
    rgb = a[..., :3].astype(int)
    orange = (rgb[..., 0] > 180) & (rgb[..., 0] - rgb[..., 2] > 120) & (rgb[..., 1] < 170) & al
    eye = (np.median(np.nonzero(orange)[1]) * sc, np.median(np.nonzero(orange)[0]) * sc) if orange.sum() > 5 else None
    # lowest-rightmost opaque point = hammer head contact
    pal_im = np.array(im)[..., 3] > 0
    yy, xx = np.nonzero(pal_im)
    right = xx > np.percentile(xx, 80)
    hit = (float(np.median(xx[right])), float(yy[right].max()))
    poses.append(dict(im=im, anchor=(ax * sc, im.height - 1), eye=eye, hit=hit))

FW = max(p['im'].width for p in poses) + 40
FH = max(p['im'].height for p in poses) + 10
PV = [FW // 2 - 4, FH - 4]


def fr(i, dx=0, dy=0, br=0, eye_k=1.0):
    P = poses[i]
    f = Image.new('RGBA', (FW, FH), (0, 0, 0, 0))
    x, y = int(round(PV[0] - P['anchor'][0] + dx)), int(round(PV[1] - P['anchor'][1] + dy))
    f.paste(P['im'], (x, y), P['im'])
    if br: f = breathe(f, y + int(P['im'].height * 0.62), br)
    if P['eye'] and eye_k:
        ex, ey = x + P['eye'][0], y + P['eye'][1] + br
        f = glow(f, ex, ey, 8, (255, 150, 60), 0.6 * eye_k)
        d = ImageDraw.Draw(f)
        d.point((ex, ey), fill=(255, int(150 + 90 * eye_k), int(60 + 120 * eye_k), 255))
    return f, (x, y)


idle = [fr(0, br=b, eye_k=k)[0] for b, k in ((0, 1), (1, .8), (1, .6), (0, .9))]
s3, (x3, y3) = fr(2)
hx, hy = poses[2]['hit']
strike = [fr(0)[0], fr(1)[0], fr(1, dy=-2)[0], impact(s3.copy(), x3 + hx, y3 + hy),
          impact(fr(2)[0], x3 + hx, y3 + hy, 1), fr(0, br=1)[0]]
hurt = [flash(fr(0, dx=-3)[0]), fr(0, dx=-2, eye_k=0.3)[0]]
death = [fr(2)[0], fr(2, dy=2, eye_k=.5)[0], dissolve(fr(2, dy=3, eye_k=.2)[0], 0.15, 1),
         dissolve(fr(2, dy=4, eye_k=0)[0], 0.35, 2), dissolve(fr(2, dy=5, eye_k=0)[0], 0.6, 3),
         dissolve(fr(2, dy=6, eye_k=0)[0], 0.85, 4)]
anims = {'idle': (idle, 4), 'strike': (strike, 10), 'hurt': (hurt, 8), 'death': (death, 6)}

BG = (26, 24, 32, 255)
S = 3
os.makedirs(os.path.dirname(out) or '.', exist_ok=True)
# poses strip (pixel art, raw size + 3x preview)
strip = Image.new('RGBA', (sum(p['im'].width + 8 for p in poses), FH), (0, 0, 0, 0))
x = 0
for p in poses:
    strip.paste(p['im'], (x, FH - p['im'].height), p['im']); x += p['im'].width + 8
strip.save(out + '_poses.png')
for i, p in enumerate(poses):
    p['im'].save(f'{out}_pose{i}.png')
import json as _j; _j.dump([dict(anchor=p['anchor'], eye=p['eye'], hit=p['hit'], size=p['im'].size) for p in poses], open(out + '_meta.json', 'w'))
bg = Image.new('RGBA', strip.size, BG); bg.alpha_composite(strip)
bg.resize((strip.width * S, strip.height * S), Image.NEAREST).save(out + '_poses_x3.png')
# sheet + gifs
sheet = Image.new('RGBA', (FW * 6, FH * 4), (0, 0, 0, 0))
for r, (n, (frames, fps)) in enumerate(anims.items()):
    for c, f in enumerate(frames): sheet.paste(f, (c * FW, r * FH))
    gf = []
    for f in frames:
        b = Image.new('RGBA', (FW, FH), BG); b.alpha_composite(f)
        gf.append(b.convert('RGB').resize((FW * S, FH * S), Image.NEAREST))
    hold = [int(1000 / fps)] * len(gf); hold[-1] += 400 if n != 'idle' else 0
    gf[0].save(f'{out}_{n}.gif', save_all=True, append_images=gf[1:], duration=hold, loop=0, disposal=1)
sheet.save(out + '_sheet.png')
print('frame', FW, FH, 'scale', round(sc, 3), 'colors', len(pal), 'eyes', [p['eye'] is not None for p in poses])
