"""Boss sprites for Parts II-III: the Faceless Archivist and the Last Singer. 96x112 frames, pivot [48,110].

archivist: idle 4, talk 2, cast 6, vanish 5, appear 5, hurt 2, death 7 (mask cracks, a human face shows)
singer:    idle 4, sing 6 (sound rings), hurt 2, death 6, sit_quiet 5 (peaceful ending: sits down and falls silent)

usage: python3 bosses.py <out_sprites_dir>
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, outline, hx, glow
from npc import shade_pass
from mech import write_sheet

P = PAL
FW, FH, PX, GY = 96, 112, 48, 109

def finish(im, rim=True):
    a = shade_pass(np.array(im))
    return outline(Image.fromarray(a))

def white(im, k=0.75):
    a = np.array(im).astype(np.float32); m = a[..., 3] > 0
    a[m, :3] = a[m, :3] + (255 - a[m, :3]) * k
    return Image.fromarray(a.astype(np.uint8))

def fade(im, alpha):
    a = np.array(im); a[..., 3] = (a[..., 3] * alpha).astype(np.uint8); return Image.fromarray(a)

def page(d, x, y, ang, s=1.0, col=None):
    c, sn = math.cos(ang), math.sin(ang)
    pts = [(-4, -3), (4, -3), (4, 3), (-4, 3)]
    pts = [(x + (px * c - py * sn * 0.5) * s, y + (px * sn + py * c) * s) for px, py in pts]
    d.polygon(pts, fill=col or P['W'])
    d.line([pts[0], pts[1]], fill=P['L'])
    mx, my = (pts[0][0] + pts[2][0]) / 2, (pts[0][1] + pts[2][1]) / 2
    d.line([mx - 2 * s, my, mx + 2 * s, my], fill=P['l'])

# ---------------------------------------------------------------- ARCHIVIST

def archivist(t=0.0, arm=0.0, lines=False, crack=0, mask_off=False, sway=0, orbit_r=34, orbit_n=7, spread=0.0, bow=0):
    """t: orbit phase; arm: 0 = hands folded, 1 = raised forward casting; crack 0..3; bow: lean forward in pixels."""
    im = canvas(FW, FH); d = ImageDraw.Draw(im)
    cx = PX + sway
    top = 14 + bow // 2
    # orbiting pages behind
    pages = []
    for i in range(orbit_n):
        a = t + i * math.tau / orbit_n
        px_ = cx + math.cos(a) * (orbit_r + spread * 20); py_ = 52 + math.sin(a) * (orbit_r * 0.35 + spread * 14) - spread * 8 * math.sin(a * 2)
        pages.append((math.sin(a), px_, py_, a))
    for z, x, y, a in pages:
        if z < 0: page(d, x, y, a * 0.7, 1.0, P['L'])
    # long mantle stitched from pages: wide hem, rows of text
    hem = GY
    body = [(cx - 9 + bow, top + 16), (cx + 9 + bow, top + 16), (cx + 16, hem - 20), (cx + 24, hem), (cx - 24, hem), (cx - 16, hem - 20)]
    d.polygon(body, fill=P['g'])
    # page patches with lines of writing
    rng = np.random.default_rng(17)
    for row, y in enumerate(range(top + 28, hem - 4, 6)):
        w = int(8 + (y - top) * 0.2)
        x = cx - w + int(rng.integers(0, 5))
        while x < cx + w - 4:
            pw = int(rng.integers(4, 8)); ph = int(rng.integers(4, 7))
            if rng.random() < 0.45:
                c = P['L'] if rng.random() < 0.6 else P['l']
                d.polygon([(x, y), (x + pw, y + int(rng.integers(-1, 2))), (x + pw, y + ph), (x, y + ph - int(rng.integers(0, 2)))], fill=c)
                for ly in range(y + 2, y + ph - 1, 2): d.line([x + 1, ly, x + pw - 1 - int(rng.integers(0, 3)), ly], fill=P['g'])
            x += pw + int(rng.integers(1, 5))
    d.line([cx - 16, hem - 20, cx - 24, hem], fill=P['L'])
    for fx in (-12, -4, 6, 14):
        d.line([cx + fx * 0.5 + bow, top + 22, cx + fx, hem - 1], fill=P['G'])
    # ragged hem: hanging loose pages
    for x in range(cx - 23, cx + 23, 5):
        d.polygon([(x, hem), (x + 4, hem), (x + 3, hem + 2 + (x % 3)), (x, hem + 1)], fill=P['L'])
    # shoulders / high collar
    d.polygon([(cx - 14 + bow, top + 18), (cx - 6 + bow, top + 10), (cx + 7 + bow, top + 10), (cx + 15 + bow, top + 18), (cx + bow, top + 22)], fill=P['G'])
    # arms
    if arm < 0.5:  # hands folded at the waist, long sleeves
        d.polygon([(cx - 12 + bow, top + 18), (cx - 4 + bow, top + 34), (cx + 8 + bow, top + 34), (cx + 13 + bow, top + 18), (cx + 6 + bow, top + 30), (cx - 4 + bow, top + 28)], fill=P['g'])
        d.rectangle([cx + 1 + bow, top + 32, cx + 6 + bow, top + 35], fill=P['W'])
    else:
        k = (arm - 0.5) * 2
        ex = cx + 14 + 10 * k + bow; ey = top + 28 - 14 * k
        d.polygon([(cx + 8 + bow, top + 16), (cx + 14 + bow, top + 18), (ex + 4, ey + 3), (ex - 2, ey + 6)], fill=P['g'])
        d.polygon([(ex, ey), (ex + 6, ey - 3), (ex + 7, ey + 1), (ex + 2, ey + 4)], fill=P['W'])  # pale long hand
        d.line([ex + 6, ey - 3, ex + 9, ey - 4], fill=P['W'])
        d.polygon([(cx - 12 + bow, top + 18), (cx - 16 + bow, top + 36), (cx - 10 + bow, top + 36), (cx - 6 + bow, top + 20)], fill=P['g'])
    # hood
    hx_, hy = cx + 2 + bow, top
    d.polygon([(hx_ - 10, hy + 16), (hx_ - 9, hy + 4), (hx_ - 3, hy - 4), (hx_ + 4, hy - 3), (hx_ + 9, hy + 4), (hx_ + 10, hy + 16)], fill=P['G'])
    d.line([hx_ - 9, hy + 4, hx_ - 3, hy - 4], fill=P['g'])
    # the blank mask
    if mask_off:
        d.ellipse([hx_ - 5, hy + 1, hx_ + 6, hy + 15], fill=P['S3'])
        d.point((hx_ + 1, hy + 7), fill=P['K']); d.point((hx_ + 4, hy + 7), fill=P['K'])
        d.line([hx_ + 2, hy + 8, hx_ + 3, hy + 10], fill=P['S1']); d.line([hx_ + 1, hy + 12, hx_ + 4, hy + 12], fill=P['S1'])
        d.line([hx_ - 4, hy + 4, hx_ - 4, hy + 12], fill=P['S1'])
        for (fx, fy) in ((hx_ - 7, hy + 14), (hx_ + 8, hy + 12), (hx_ + 6, hy + 18)):  # mask shards falling
            d.polygon([(fx, fy), (fx + 3, fy + 1), (fx + 1, fy + 3)], fill=P['W'])
    else:
        d.ellipse([hx_ - 5, hy + 1, hx_ + 6, hy + 15], fill=P['W'])
        d.line([hx_ - 4, hy + 4, hx_ - 4, hy + 12], fill=P['L']); d.line([hx_ + 5, hy + 5, hx_ + 5, hy + 11], fill=P['L'])
        if lines:
            for k, y in enumerate((hy + 5, hy + 8, hy + 11)):
                d.line([hx_ - 2 + (k % 2), y, hx_ + 4 - (k % 2), y], fill=P['l'])
        if crack:
            pts = [(hx_ + 1, hy + 1), (hx_, hy + 5), (hx_ + 2, hy + 8), (hx_ + 1, hy + 11), (hx_ + 3, hy + 15)][:2 + crack]
            d.line(pts, fill=P['K'])
            if crack >= 2: d.line([hx_ + 2, hy + 8, hx_ + 5, hy + 7], fill=P['K'])
            if crack >= 3:
                d.line([hx_, hy + 5, hx_ - 3, hy + 6], fill=P['K'])
                d.polygon([(hx_ + 1, hy + 8), (hx_ + 3, hy + 9), (hx_ + 2, hy + 11)], fill=P['S2'])  # skin under the crack
    for z, x, y, a in pages:
        if z >= 0: page(d, x, y, a * 0.7, 1.15)
    return finish(im)

def archivist_sheet():
    T = math.tau
    idle = [archivist(t=k * T / 16) for k in range(4)]
    talk = [archivist(t=0, lines=True), archivist(t=0.2, lines=False)]
    cast = [archivist(t=0.4 + k * 0.5, arm=min(1, 0.5 + k * 0.2), spread=min(1, k * 0.25), lines=k >= 2) for k in range(6)]
    vanish = []
    for k in range(5):
        f = archivist(t=k * 0.6, spread=k * 0.3, orbit_n=7 + k * 3)
        vanish.append(fade(f, 1 - k * 0.2))
    appear = list(reversed(vanish))
    hurt = [white(archivist(t=0.3, sway=-2)), archivist(t=0.3, sway=-2, crack=1)]
    death = [archivist(t=0, crack=1), archivist(t=0.1, crack=2, spread=0.2), archivist(t=0.2, crack=3, spread=0.5, bow=2),
             archivist(t=0.3, crack=3, spread=0.8, bow=4), archivist(t=0.4, mask_off=True, spread=1.1, bow=4),
             archivist(t=0.5, mask_off=True, spread=1.4, bow=4, orbit_n=12), fade(archivist(t=0.6, mask_off=True, spread=1.8, bow=4, orbit_n=14), 0.6)]
    return {'idle': (idle, 4, True), 'talk': (talk, 4, True), 'cast': (cast, 10, False), 'vanish': (vanish, 10, False),
            'appear': (appear, 10, False), 'hurt': (hurt, 10, False), 'death': (death, 6, False)}

# ---------------------------------------------------------------- SINGER

def singer(phase=0.0, mouth=1, arms=0.0, rings=0, sit=0.0, sway=0, dust=True):
    """Very thin, tall old man in a burgundy choir robe with faded gold; hood down, grey hair to the shoulders;
    mouth always open; thin bright lines of sound. sit: 0 standing .. 1 seated on the floor, quiet."""
    im = canvas(FW, FH); d = ImageDraw.Draw(im)
    cx = PX + sway
    drop = int(sit * 30)
    top = 12 + drop
    hem = GY
    # robe: very tall and narrow
    if sit < 0.6:
        d.polygon([(cx - 8, top + 18), (cx + 8, top + 18), (cx + 12, hem - 30), (cx + 16, hem), (cx - 16, hem), (cx - 12, hem - 30)], fill=P['R2'])
        d.polygon([(cx - 8, top + 18), (cx - 4, top + 18), (cx - 9, hem), (cx - 16, hem), (cx - 12, hem - 30)], fill=P['R3'])
    else:  # kneeling / sitting: robe pools on the floor
        d.polygon([(cx - 8, top + 18), (cx + 8, top + 18), (cx + 12, hem - 8), (cx + 26, hem), (cx - 22, hem), (cx - 12, hem - 8)], fill=P['R2'])
        d.polygon([(cx - 8, top + 18), (cx - 4, top + 18), (cx - 10, hem), (cx - 22, hem), (cx - 12, hem - 8)], fill=P['R3'])
    # faded gold embroidery: central band + hem
    d.line([cx, top + 20, cx + (2 if sit < 0.6 else 4), hem - 1], fill=P['Y1'])
    for y in range(top + 24, hem - 4, 6):
        d.point((cx + (y - top) // 40, y), fill=P['Y2']); d.point((cx - 1 + (y - top) // 40, y + 2), fill=P['Y0'])
    d.line([cx - 15, hem - 2, cx + 15, hem - 2], fill=P['Y0'])
    for x in range(cx - 14, cx + 15, 4): d.point((x, hem - 3), fill=P['Y1'])
    for fx in (-6, 5):
        d.line([cx + fx * 0.6, top + 26, cx + fx * 1.4, hem - 3], fill=P['R1'])
    # hood fallen on the shoulders
    d.polygon([(cx - 10, top + 20), (cx - 6, top + 14), (cx + 7, top + 14), (cx + 10, top + 20), (cx, top + 24)], fill=P['R1'])
    d.line([cx - 9, top + 19, cx + 9, top + 19], fill=P['Y0'])
    # arms: thin, sleeves hanging; arms > 0 opens them outward (conducting the dust)
    for s in (-1, 1):
        a = arms * (1.0 if s == 1 else 0.7)
        ex = cx + s * (9 + 10 * a); ey = top + 34 - 14 * a
        hx2 = cx + s * (12 + 16 * a); hy2 = top + 44 - 26 * a
        d.line([cx + s * 7, top + 18, ex, ey], fill=P['R2'] if s == 1 else P['R1'], width=4)
        d.polygon([(ex - 3, ey), (ex + 3, ey), (ex + s * 4, ey + 8), (ex - s * 2, ey + 6)], fill=P['R1'])  # wide sleeve
        d.line([ex, ey + 4, hx2, hy2], fill=P['S2'], width=1); d.point((hx2, hy2), fill=P['S3'])
    # head: gaunt, long grey hair
    hx_, hy = cx + 2, top
    d.ellipse([hx_ - 5, hy + 1, hx_ + 5, hy + 15], fill=P['S2'])
    d.polygon([(hx_ - 7, hy + 4), (hx_ - 3, hy - 1), (hx_ + 4, hy), (hx_ + 1, hy + 3), (hx_ - 3, hy + 6), (hx_ - 4, hy + 20), (hx_ - 8, hy + 22)], fill=P['L'])
    d.line([hx_ - 7, hy + 6, hx_ - 8, hy + 21], fill=P['W']); d.line([hx_ + 3, hy, hx_ + 5, hy + 4], fill=P['L'])
    d.point((hx_ + 3, hy + 6), fill=P['K']); d.line([hx_ + 2, hy + 5, hx_ + 4, hy + 5], fill=P['S1'])
    d.line([hx_, hy + 8, hx_ + 1, hy + 11], fill=P['S1'])  # sunken cheek
    if mouth:
        d.ellipse([hx_ + 2, hy + 10, hx_ + 5, hy + 13 + (mouth > 1)], fill=P['K'])
    else:
        d.line([hx_ + 2, hy + 12, hx_ + 4, hy + 12], fill=P['S1'])
    out = finish(im)
    d = ImageDraw.Draw(out)
    # thin lines of sound from the lips, holding the dust still
    if mouth and dust:
        mx, my = hx_ + 6, hy + 12
        for k in range(3):
            r = 6 + k * 7 + int(phase * 7) % 7
            d.arc([mx - r, my - r, mx + r, my + r], -35, 35, fill=(255, 240, 200, 210 - k * 50))
        rng = np.random.default_rng(3)
        for _ in range(14):
            x, y = int(rng.integers(cx - 40, cx + 44)), int(rng.integers(10, 80))
            d.point((x, y), fill=(240, 230, 210, 200))
            d.line([x - 2, y, x + 2, y], fill=(255, 240, 200, 60))
    for k in range(rings):
        r = 10 + k * 12
        d.ellipse([hx_ + 6 - r, hy + 12 - r * 0.8, hx_ + 6 + r, hy + 12 + r * 0.8], outline=(255, 236, 190, 200 - k * 45))
    return out

def singer_sheet():
    idle = [singer(phase=k / 4, mouth=1 + (k % 2), sway=(0, 0, 1, 0)[k]) for k in range(4)]
    sing = [singer(phase=k / 6, mouth=2, arms=min(1, k * 0.3), rings=max(0, k - 1)) for k in range(6)]
    hurt = [white(singer(mouth=2, sway=-2)), singer(mouth=1, sway=-2)]
    death = [singer(mouth=2, arms=0.6), singer(mouth=1, arms=0.3, sit=0.2), singer(mouth=1, sit=0.45),
             singer(mouth=1, sit=0.7, dust=False), singer(mouth=0, sit=1.0, dust=False), fade(singer(mouth=0, sit=1.0, dust=False), 0.5)]
    quiet = [singer(mouth=1, arms=0.2), singer(mouth=1, sit=0.3), singer(mouth=1, sit=0.65),
             singer(mouth=1, sit=1.0, dust=False), singer(mouth=0, sit=1.0, dust=False)]
    return {'idle': (idle, 4, True), 'sing': (sing, 10, False), 'hurt': (hurt, 10, False),
            'death': (death, 6, False), 'sit_quiet': (quiet, 4, False)}

if __name__ == '__main__':
    out = sys.argv[1]
    for name, fn in (('archivist', archivist_sheet), ('singer', singer_sheet)):
        os.makedirs(f'{out}/enemies/{name}', exist_ok=True)
        write_sheet(fn(), FW, FH, [PX, GY + 1], f'{out}/enemies/{name}/{name}')
        print(name)
