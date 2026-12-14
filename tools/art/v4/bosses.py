"""v4 bosses + small fliers + the seated stranger. Same frame sizes, pivots and animation rows as before.
  bell_warden 128x112 [56,110]   archivist / singer 96x112 [48,110]
  candle_wisp 32x32 [16,16]      page_swirl 48x48 [24,24]        stranger 40x48 [20,46]
usage: py bosses.py <assets/sprites>"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from paint import Canvas, ramp, hx, flash, fade, dissolve, glow
from build_people import write_sheet

T = math.tau


def base_mats(cv):
    cv.material('void', [hx('0b0a0f'), hx('141217'), hx('1d1a20'), hx('2a2629'), hx('3a3436')])
    cv.material('bone', ramp(hx('d6cfc2'), spread=0.12))
    cv.material('paper', ramp(hx('cfc6b4'), spread=0.12))
    cv.material('ink', ramp(hx('474452'), spread=0.10))
    cv.material('skin', ramp(hx('b08670'), spread=0.13, sat=0.85))
    cv.material('gold', ramp(hx('a88a4e'), spread=0.17))
    cv.material('flame', [hx('e39a45'), hx('e39a45'), hx('f4c56a'), hx('fff0c2'), hx('fff0c2')])
    cv.material('iron', ramp(hx('474452'), spread=0.14))
    cv.material('wood', ramp(hx('564939'), spread=0.12))
    cv.material('rope', ramp(hx('6f5f4a'), spread=0.12))


# ============================================================ ARCHIVIST (Part II boss)
def page_q(cv, x, y, ang, s=1.0, tone=3, z=None):
    c, sn = math.cos(ang), math.sin(ang)
    pts = [(-4, -3), (4, -3), (4, 3), (-4, 3)]
    pts = [(x + (px * c - py * sn * 0.5) * s, y + (px * sn + py * c) * s) for px, py in pts]
    zz = cv.poly(pts, 'paper', tone, z=z)
    mx, my = (pts[0][0] + pts[2][0]) / 2, (pts[0][1] + pts[2][1]) / 2
    cv.line([(mx - 2 * s, my - 1), (mx + 2 * s, my - 1)], 'ink', 2, z=zz + .1, flat=True)
    cv.line([(mx - 2 * s, my + 1), (mx + 1 * s, my + 1)], 'ink', 2, z=zz + .1, flat=True)


def archivist(t=0.0, arm=0.0, lines=False, crack=0, mask_off=False, sway=0, orbit_r=34, orbit_n=7, spread=0.0, bow=0):
    FW, FH, PX, GY = 96, 112, 48, 109
    cv = Canvas(FW, FH); base_mats(cv)
    cv.material('robe', ramp(hx('5a5664'), spread=0.12))
    cv.material('hood', ramp(hx('3a3744'), spread=0.11))
    cv.material('mask', ramp(hx('e2dccf'), spread=0.10))
    cx = PX + sway
    top = 14 + bow // 2
    pages = []
    for i in range(orbit_n):
        a = t + i * T / orbit_n
        px_ = cx + math.cos(a) * (orbit_r + spread * 20); py_ = 52 + math.sin(a) * (orbit_r * 0.35 + spread * 14) - spread * 8 * math.sin(a * 2)
        pages.append((math.sin(a), px_, py_, a))
    for zz, x, y, a in pages:
        if zz < 0: page_q(cv, x, y, a * 0.7, 1.0, tone=1.5, z=1)
    hem = GY
    body = [(cx - 9 + bow, top + 16), (cx + 9 + bow, top + 16), (cx + 16, hem - 20), (cx + 24, hem), (cx - 24, hem), (cx - 16, hem - 20)]
    zb = cv.poly(body, 'robe', 2, z=10)
    # the mantle is stitched from pages: patches with lines of writing, darker toward the floor
    rng = np.random.default_rng(17)
    for row, y in enumerate(range(top + 26, hem - 4, 6)):
        w = int(8 + (y - top) * 0.2)
        x = cx - w + int(rng.integers(0, 5))
        while x < cx + w - 4:
            pw = int(rng.integers(4, 8)); ph = int(rng.integers(4, 7))
            if rng.random() < 0.5:
                tone = 3.4 - row * 0.12 - (0.8 if rng.random() < 0.4 else 0)
                cv.poly([(x, y), (x + pw, y + int(rng.integers(-1, 2))), (x + pw, y + ph), (x, y + ph - int(rng.integers(0, 2)))], 'paper', tone, z=11, flat=True)
                for ly in range(y + 2, y + ph - 1, 2):
                    cv.line([(x + 1, ly), (x + pw - 1 - int(rng.integers(0, 3)), ly)], 'ink', 2, z=11.1, flat=True)
                cv.line([(x, y + ph), (x + pw, y + ph)], 'robe', 0.5, z=11.05, flat=True)      # patch casts a hairline shadow
            x += pw + int(rng.integers(1, 5))
    for fx in (-12, -4, 6, 14):
        cv.line([(cx + fx * 0.5 + bow, top + 22), (cx + fx, hem - 1)], 'robe', 0.6, z=10.5, flat=True)
        cv.line([(cx + fx * 0.5 + bow + 1, top + 24), (cx + fx + 1, hem - 2)], 'robe', 3.2, z=10.4, flat=True)
    for x in range(cx - 23, cx + 23, 5):                                              # loose pages on the hem
        cv.poly([(x, hem), (x + 4, hem), (x + 3, hem + 2 + (x % 3)), (x, hem + 1)], 'paper', 2.6, z=12)
    cv.poly([(cx - 14 + bow, top + 18), (cx - 6 + bow, top + 10), (cx + 7 + bow, top + 10), (cx + 15 + bow, top + 18), (cx + bow, top + 22)], 'hood', 2, z=20, sep=True)
    if arm < 0.5:
        cv.poly([(cx - 12 + bow, top + 18), (cx - 4 + bow, top + 34), (cx + 8 + bow, top + 34), (cx + 13 + bow, top + 18), (cx + 6 + bow, top + 30), (cx - 4 + bow, top + 28)], 'robe', 2.6, z=25, sep=True)
        cv.rect([cx + 1 + bow, top + 32, cx + 6 + bow, top + 35], 'mask', 2, z=26, sep=True)
        cv.line([(cx + 2 + bow, top + 33), (cx + 5 + bow, top + 33)], 'mask', 4, z=26.1, flat=True)
    else:
        k = (arm - 0.5) * 2
        ex = cx + 14 + 10 * k + bow; ey = top + 28 - 14 * k
        cv.poly([(cx + 8 + bow, top + 16), (cx + 14 + bow, top + 18), (ex + 4, ey + 3), (ex - 2, ey + 6)], 'robe', 2.6, z=25, sep=True)
        cv.poly([(ex, ey), (ex + 6, ey - 3), (ex + 7, ey + 1), (ex + 2, ey + 4)], 'mask', 2.5, z=26, sep=True)
        cv.line([(ex + 6, ey - 3), (ex + 10, ey - 4)], 'mask', 3, z=26.1)
        cv.line([(ex + 6, ey - 1), (ex + 9, ey - 1)], 'mask', 2, z=26.1)
        cv.poly([(cx - 12 + bow, top + 18), (cx - 16 + bow, top + 36), (cx - 10 + bow, top + 36), (cx - 6 + bow, top + 20)], 'robe', 1.6, z=24)
    hx_, hy = cx + 2 + bow, top
    cv.poly([(hx_ - 10, hy + 16), (hx_ - 9, hy + 4), (hx_ - 3, hy - 4), (hx_ + 4, hy - 3), (hx_ + 9, hy + 4), (hx_ + 10, hy + 16)], 'hood', 2, z=30)
    cv.ellipse([hx_ - 6, hy + 0, hx_ + 7, hy + 16], 'void', 1, z=30.5, flat=True)              # hood opening
    if mask_off:
        cv.ellipse([hx_ - 5, hy + 1, hx_ + 6, hy + 15], 'skin', 2.3, z=31)
        cv.px(hx_ + 1, hy + 7, 'void', 0, z=31.5, flat=True); cv.px(hx_ + 4, hy + 7, 'void', 0, z=31.5, flat=True)
        cv.line([(hx_ + 1, hy + 6), (hx_ + 2, hy + 6)], 'skin', 4, z=31.5, flat=True)
        cv.line([(hx_ + 2, hy + 8), (hx_ + 3, hy + 10)], 'skin', 1, z=31.5, flat=True)
        cv.line([(hx_ + 1, hy + 12), (hx_ + 4, hy + 12)], 'skin', 0.5, z=31.5, flat=True)
        cv.line([(hx_ - 4, hy + 4), (hx_ - 4, hy + 12)], 'skin', 1, z=31.5, flat=True)
        for (fx, fy) in ((hx_ - 7, hy + 14), (hx_ + 8, hy + 12), (hx_ + 6, hy + 18)):
            cv.poly([(fx, fy), (fx + 3, fy + 1), (fx + 1, fy + 3)], 'mask', 3, z=40)
    else:
        cv.ellipse([hx_ - 5, hy + 1, hx_ + 6, hy + 15], 'mask', 2.5, z=31)
        cv.line([(hx_ - 4, hy + 4), (hx_ - 4, hy + 12)], 'mask', 1.2, z=31.2, flat=True)
        cv.line([(hx_ - 2, hy + 2), (hx_ + 3, hy + 2)], 'mask', 4, z=31.2, flat=True)
        cv.line([(hx_ + 5, hy + 5), (hx_ + 5, hy + 11)], 'mask', 1.6, z=31.2, flat=True)
        if lines:
            for k, y in enumerate((hy + 5, hy + 8, hy + 11)):
                cv.line([(hx_ - 2 + (k % 2), y), (hx_ + 4 - (k % 2), y)], 'ink', 2, z=31.3, flat=True)
        if crack:
            pts = [(hx_ + 1, hy + 1), (hx_, hy + 5), (hx_ + 2, hy + 8), (hx_ + 1, hy + 11), (hx_ + 3, hy + 15)][:2 + crack]
            cv.line(pts, 'void', 0, z=31.4, flat=True)
            if crack >= 2: cv.line([(hx_ + 2, hy + 8), (hx_ + 5, hy + 7)], 'void', 0, z=31.4, flat=True)
            if crack >= 3:
                cv.line([(hx_, hy + 5), (hx_ - 3, hy + 6)], 'void', 0, z=31.4, flat=True)
                cv.poly([(hx_ + 1, hy + 8), (hx_ + 3, hy + 9), (hx_ + 2, hy + 11)], 'skin', 2, z=31.5, flat=True)
    for zz, x, y, a in pages:
        if zz >= 0: page_q(cv, x, y, a * 0.7, 1.15, tone=3, z=50)
    return cv.finish()


def archivist_sheet():
    idle = [archivist(t=k * T / 16) for k in range(4)]
    talk = [archivist(t=0, lines=True), archivist(t=0.2, lines=False)]
    cast = [archivist(t=0.4 + k * 0.5, arm=min(1, 0.5 + k * 0.2), spread=min(1, k * 0.25), lines=k >= 2) for k in range(6)]
    for k in range(2, 6):
        cast[k] = glow(cast[k], 48 + 34, 30, 14 + k * 2, (230, 222, 200), 0.35)
    vanish = [fade(archivist(t=k * 0.6, spread=k * 0.3, orbit_n=7 + k * 3), 1 - k * 0.2) for k in range(5)]
    appear = list(reversed(vanish))
    hurt = [flash(archivist(t=0.3, sway=-2)), archivist(t=0.3, sway=-2, crack=1)]
    death = [archivist(t=0, crack=1), archivist(t=0.1, crack=2, spread=0.2), archivist(t=0.2, crack=3, spread=0.5, bow=2),
             archivist(t=0.3, crack=3, spread=0.8, bow=4), archivist(t=0.4, mask_off=True, spread=1.1, bow=4),
             archivist(t=0.5, mask_off=True, spread=1.4, bow=4, orbit_n=12), fade(archivist(t=0.6, mask_off=True, spread=1.8, bow=4, orbit_n=14), 0.6)]
    return {'idle': (idle, 4, True), 'talk': (talk, 4, True), 'cast': (cast, 10, False), 'vanish': (vanish, 10, False),
            'appear': (appear, 10, False), 'hurt': (hurt, 10, False), 'death': (death, 6, False)}


# ============================================================ SINGER (Part III boss)
def singer(phase=0.0, mouth=1, arms=0.0, rings=0, sit=0.0, sway=0, dust=True):
    FW, FH, PX, GY = 96, 112, 48, 109
    cv = Canvas(FW, FH); base_mats(cv)
    cv.material('robe', ramp(hx('6a2a33'), spread=0.13))
    cv.material('robe_b', ramp(hx('4a1c24'), spread=0.10))
    cv.material('hair', ramp(hx('a8a2ad'), spread=0.15))
    cx = PX + sway
    drop = int(sit * 30)
    top = 12 + drop
    hem = GY
    if sit < 0.6:
        cv.poly([(cx - 8, top + 18), (cx + 8, top + 18), (cx + 12, hem - 30), (cx + 16, hem), (cx - 16, hem), (cx - 12, hem - 30)], 'robe', 2, z=10)
        cv.poly([(cx - 8, top + 18), (cx - 4, top + 18), (cx - 9, hem), (cx - 16, hem), (cx - 12, hem - 30)], 'robe', 2.9, z=10.2, flat=True)
    else:
        cv.poly([(cx - 8, top + 18), (cx + 8, top + 18), (cx + 12, hem - 8), (cx + 26, hem), (cx - 22, hem), (cx - 12, hem - 8)], 'robe', 2, z=10)
        cv.poly([(cx - 8, top + 18), (cx - 4, top + 18), (cx - 10, hem), (cx - 22, hem), (cx - 12, hem - 8)], 'robe', 2.9, z=10.2, flat=True)
    # faded gold embroidery: centre band of three-ring knots, hem border
    cv.line([(cx, top + 20), (cx + (2 if sit < 0.6 else 4), hem - 1)], 'gold', 1.4, z=11, flat=True)
    for y in range(top + 24, hem - 4, 6):
        ox = (y - top) // 40
        cv.px(cx + ox, y, 'gold', 3.5, z=11.1, flat=True); cv.px(cx - 1 + ox, y + 2, 'gold', 1, z=11.1, flat=True)
        cv.px(cx + 1 + ox, y + 2, 'gold', 2, z=11.1, flat=True)
    cv.line([(cx - 15, hem - 2), (cx + 15, hem - 2)], 'gold', 1, z=11, flat=True)
    for x in range(cx - 14, cx + 15, 4): cv.px(x, hem - 3, 'gold', 3, z=11.1, flat=True)
    for fx in (-6, 5):
        cv.line([(cx + fx * 0.6, top + 26), (cx + fx * 1.4, hem - 3)], 'robe', 0.6, z=10.5, flat=True)
        cv.line([(cx + fx * 0.6 + 1, top + 28), (cx + fx * 1.4 + 1, hem - 4)], 'robe', 3.3, z=10.4, flat=True)
    # hood fallen on the shoulders, gold trim
    cv.poly([(cx - 10, top + 20), (cx - 6, top + 14), (cx + 7, top + 14), (cx + 10, top + 20), (cx, top + 24)], 'robe_b', 2, z=20, sep=True)
    cv.line([(cx - 9, top + 19), (cx + 9, top + 19)], 'gold', 1.5, z=20.1, flat=True)
    for s_ in (-1, 1):
        a = arms * (1.0 if s_ == 1 else 0.7)
        ex = cx + s_ * (9 + 10 * a); ey = top + 34 - 14 * a
        hx2 = cx + s_ * (12 + 16 * a); hy2 = top + 44 - 26 * a
        z = 25 if s_ == 1 else 5
        cv.line([(cx + s_ * 7, top + 18), (ex, ey)], 'robe' if s_ == 1 else 'robe_b', 2.4 if s_ == 1 else 1.4, width=4, z=z, sep=s_ == 1)
        cv.poly([(ex - 3, ey), (ex + 3, ey), (ex + s_ * 4, ey + 8), (ex - s_ * 2, ey + 6)], 'robe_b', 1.8, z=z + .1, sep=s_ == 1)
        cv.line([(ex, ey + 4), (hx2, hy2)], 'skin', 1.5, z=z + .2)
        cv.line([(hx2, hy2), (hx2 + s_ * 2, hy2 - 1)], 'skin', 3, z=z + .3)        # long thin fingers
    hx_, hy = cx + 2, top
    cv.ellipse([hx_ - 5, hy + 1, hx_ + 5, hy + 15], 'skin', 2.2, z=30)
    cv.poly([(hx_ - 7, hy + 4), (hx_ - 3, hy - 1), (hx_ + 4, hy), (hx_ + 1, hy + 3), (hx_ - 3, hy + 6), (hx_ - 4, hy + 20), (hx_ - 8, hy + 22)], 'hair', 2, z=31)
    for k in range(3):
        cv.line([(hx_ - 7 + k, hy + 6 + k), (hx_ - 8 + k, hy + 21)], 'hair', 3.5 if k == 0 else 1.2, z=31.1, flat=True)
    cv.line([(hx_ + 3, hy), (hx_ + 5, hy + 4)], 'hair', 3, z=31.1)
    cv.px(hx_ + 3, hy + 6, 'void', 0, z=31.2, flat=True); cv.line([(hx_ + 2, hy + 5), (hx_ + 4, hy + 5)], 'skin', 0.8, z=31.2, flat=True)
    cv.line([(hx_, hy + 8), (hx_ + 1, hy + 11)], 'skin', 0.8, z=31.2, flat=True)               # sunken cheek
    cv.px(hx_ + 5, hy + 8, 'skin', 3.5, z=31.2, flat=True)                                     # nose
    if mouth:
        cv.ellipse([hx_ + 2, hy + 10, hx_ + 5, hy + 13 + (mouth > 1)], 'void', 0, z=31.3, flat=True)
    else:
        cv.line([(hx_ + 2, hy + 12), (hx_ + 4, hy + 12)], 'skin', 0.5, z=31.3, flat=True)
    out = cv.finish()
    d = ImageDraw.Draw(out)
    if mouth and dust:
        mx, my = hx_ + 6, hy + 12
        for k in range(3):
            r = 6 + k * 7 + int(phase * 7) % 7
            d.arc([mx - r, my - r, mx + r, my + r], -35, 35, fill=(255, 240, 200, 210 - k * 50))
        rng = np.random.default_rng(3)
        for _ in range(14):
            x, y = int(rng.integers(cx - 40, cx + 44)), int(rng.integers(10, 80))
            d.point((x, y), fill=(240, 230, 210, 200)); d.line([x - 2, y, x + 2, y], fill=(255, 240, 200, 60))
    for k in range(rings):
        r = 10 + k * 12
        d.ellipse([hx_ + 6 - r, hy + 12 - r * 0.8, hx_ + 6 + r, hy + 12 + r * 0.8], outline=(255, 236, 190, 200 - k * 45))
    return out


def singer_sheet():
    idle = [singer(phase=k / 4, mouth=1 + (k % 2), sway=(0, 0, 1, 0)[k]) for k in range(4)]
    sing = [singer(phase=k / 6, mouth=2, arms=min(1, k * 0.3), rings=max(0, k - 1)) for k in range(6)]
    hurt = [flash(singer(mouth=2, sway=-2)), singer(mouth=1, sway=-2)]
    death = [singer(mouth=2, arms=0.6), singer(mouth=1, arms=0.3, sit=0.2), singer(mouth=1, sit=0.45),
             singer(mouth=1, sit=0.7, dust=False), singer(mouth=0, sit=1.0, dust=False), fade(singer(mouth=0, sit=1.0, dust=False), 0.5)]
    quiet = [singer(mouth=1, arms=0.2), singer(mouth=1, sit=0.3), singer(mouth=1, sit=0.65),
             singer(mouth=1, sit=1.0, dust=False), singer(mouth=0, sit=1.0, dust=False)]
    return {'idle': (idle, 4, True), 'sing': (sing, 10, False), 'hurt': (hurt, 10, False),
            'death': (death, 6, False), 'sit_quiet': (quiet, 4, False)}


# ============================================================ BELL WARDEN (Part I boss)
def warden_frame(pose='idle', t=0, fl=False, collapse=0.0):
    W, H = 128, 112
    cv = Canvas(W, H); base_mats(cv)
    cv.material('robe', ramp(hx('55525f'), spread=0.13))
    cv.material('bellhood', ramp(hx('8a6d3c'), spread=0.17))
    cv.material('skin', ramp(hx('6e4c3f'), spread=0.12))
    g = 110
    sway = [0, 1, 1, 0][t % 4] if pose == 'idle' else 0
    sink = int(collapse * 40)
    bx = 56 + sway
    top = 36 + sink
    # chains to the ceiling: alternating links
    for k, (x0, x1) in enumerate(((bx - 6, bx - 14), (bx + 2, bx + 6), (bx + 10, bx + 22))):
        if collapse < 0.5:
            n = int((top + 10) / 3)
            for i in range(n):
                f = i / n; x = x1 + (x0 - x1) * f; y = (top + 10) * f
                cv.px(x, y, 'iron', 3.2 if i % 2 else 1.6, z=1, flat=True)
                if i % 2: cv.px(x + 1, y, 'iron', 1, z=1, flat=True)
        else:
            cv.line([(x0, top + 10), (x0 - 6 + k * 6, g)], 'iron', 1.5, z=1)
    robe = [(bx + 4, top + 12), (bx - 8, top + 6), (bx - 18, top + 12), (bx - 24, top + 30), (bx - 26, g),
            (bx + 24, g - sink // 4), (bx + 20, top + 40), (bx + 16, top + 18)]
    cv.poly(robe, 'robe', 2, z=10)
    cv.poly([(bx - 8, top + 6), (bx - 18, top + 12), (bx - 24, top + 30), (bx - 26, g), (bx - 20, g), (bx - 16, top + 30), (bx - 10, top + 14)], 'robe', 3, z=10.1, flat=True)
    cv.poly([(bx + 16, top + 18), (bx + 20, top + 40), (bx + 24, g), (bx + 16, g), (bx + 14, top + 40)], 'robe', 1, z=10.1, flat=True)
    for fx in (bx - 10, bx - 2, bx + 6, bx + 12):
        cv.line([(fx, top + 34), (fx + (fx - bx) // 4, g)], 'robe', 0.6, z=10.2, flat=True)
        cv.line([(fx + 1, top + 36), (fx + 1 + (fx - bx) // 4, g - 2)], 'robe', 3.1, z=10.15, flat=True)
    hem_cut = np.zeros((H, W), bool)
    for x in range(bx - 24, bx + 24, 6):
        im = Image.new('L', (W, H)); ImageDraw.Draw(im).polygon([(x, g + 1), (x + 3, g - 4), (x + 6, g + 1)], fill=255)
        hem_cut |= np.array(im) > 127
    cv.erase(hem_cut & (cv.z < 20))
    cv.line([(bx - 18, top + 28), (bx + 18, top + 32)], 'rope', 2, width=2, z=20)
    cv.line([(bx - 2, top + 30), (bx - 4, top + 44)], 'rope', 1.5, z=20.1)
    cv.px(bx - 4, top + 45, 'rope', 3, z=20.2)
    # iron collar & mechanism plates grown into the back, with rivets
    cv.rect([bx - 12, top + 10, bx + 12, top + 16], 'iron', 1.5, z=21, sep=True)
    cv.line([(bx - 12, top + 10), (bx + 12, top + 10)], 'iron', 3.5, z=21.1, flat=True)
    for x in range(bx - 10, bx + 12, 4): cv.px(x, top + 13, 'gold', 3, z=21.2, flat=True)
    for y in range(top + 20, top + 50, 8):
        cv.rect([bx - 20, y, bx - 14, y + 5], 'iron', 1.5, z=21, sep=True)
        cv.line([(bx - 20, y), (bx - 14, y)], 'iron', 3, z=21.1, flat=True)
        cv.px(bx - 17, y + 2, 'flame' if collapse < 0.3 else 'gold', 2, z=21.2, flat=True, glow=collapse < 0.3)
    # hood shaped like a bell; a single ember eye in the dark mouth
    hx_ = bx + 6 + (3 if pose == 'strike' and t in (2, 3) else 0)
    cv.poly([(hx_ - 10, top + 14), (hx_ - 7, top - 2), (hx_, top - 8), (hx_ + 7, top - 2), (hx_ + 12, top + 14)], 'bellhood', 2, z=30)
    cv.line([(hx_ - 7, top - 2), (hx_ - 10, top + 14)], 'bellhood', 3.6, z=30.1, flat=True)
    cv.line([(hx_ - 4, top - 3), (hx_ - 6, top + 12)], 'bellhood', 3, z=30.1, flat=True)
    cv.line([(hx_ + 7, top - 1), (hx_ + 11, top + 13)], 'bellhood', 1, z=30.1, flat=True)
    cv.line([(hx_ - 1, top - 8), (hx_ + 1, top - 8)], 'gold', 4, z=30.2, flat=True)
    cv.ellipse([hx_ - 6, top + 6, hx_ + 8, top + 16], 'void', 0, z=31, flat=True)
    if not collapse:
        cv.px(hx_ + 3, top + 10, 'flame', 3, z=31.5, glow=True); cv.px(hx_ + 4, top + 10, 'flame', 1, z=31.5, glow=True)
    cv.line([(hx_ - 10, top + 14), (hx_ + 12, top + 14)], 'bellhood', 0.5, z=31.1, flat=True)
    cv.line([(hx_ - 10, top + 15), (hx_ + 12, top + 15)], 'gold', 3, z=31.2, flat=True)
    # arm + hammer
    if pose == 'strike': ang = [120, 150, 20, -40, -40, 60][t]
    elif pose == 'death': ang = -80
    else: ang = -60 + sway * 4
    a = np.radians(ang)
    sh = np.array([bx + 10, top + 20])
    hand = sh + np.array([np.cos(a) * 14, -np.sin(a) * 14])
    cv.line([sh, hand], 'robe', 2.6, width=5, z=40, sep=True)
    head = hand + np.array([np.cos(a) * 30, -np.sin(a) * 30])
    cv.line([hand, head], 'wood', 2, width=3, z=41)
    cv.line([hand + [0, -1], head + [0, -1]], 'wood', 3.5, z=41.1, flat=True)
    perp = np.array([np.sin(a) * 11, np.cos(a) * 11]); fwd = np.array([np.cos(a), -np.sin(a)])
    hp = [head - perp - fwd * 2, head + perp - fwd * 2, head + perp + fwd * 12, head - perp + fwd * 12]
    cv.poly(hp, 'iron', 2, z=42, sep=True)
    cv.line(hp[0:2], 'iron', 4, z=42.1, flat=True); cv.line(hp[2:4], 'iron', 0.6, z=42.1, flat=True)
    cv.line([(hp[0] + hp[3]) / 2, (hp[1] + hp[2]) / 2], 'gold', 2, z=42.2, flat=True)
    cv.ellipse([hand[0] - 3, hand[1] - 3, hand[0] + 3, hand[1] + 3], 'skin', 2, z=43, sep=True)
    im = cv.finish()
    d = ImageDraw.Draw(im)
    if pose == 'strike' and t == 3:
        for k, c in enumerate(((236, 230, 214, 255), (138, 166, 184, 230), (86, 119, 143, 200))):
            d.arc([head[0] - 18 - k * 6, g - 8 - k * 2, head[0] + 18 + k * 6, g + 8 + k * 2], 180, 360, fill=c, width=1)
        for k in range(6):  # stone chips
            d.point((head[0] - 10 + k * 4, g - 4 - (k % 3) * 3), fill=(156, 150, 163, 255))
    if fl: im = flash(im)
    if collapse > 0.6: im = dissolve(im, (collapse - 0.6) * 2, seed=int(collapse * 10))
    return im


def warden_sheet():
    return {'idle': ([warden_frame('idle', t) for t in range(4)], 4, True),
            'strike': ([warden_frame('strike', t) for t in range(6)], 10, False),
            'hurt': ([warden_frame('idle', 0, fl=True), warden_frame('idle', 1)], 10, False),
            'death': ([warden_frame('death', 0, collapse=c) for c in (0.1, 0.3, 0.5, 0.7, 0.85, 0.95)], 6, False)}


# ============================================================ CANDLE WISP
def wisp(t, fl=False, burst=0.0):
    cv = Canvas(32, 32); base_mats(cv)
    cv.material('wax', ramp(hx('cfc6b4'), spread=0.13))
    cx, cy = 16, 17 + int(round(2 * math.sin(t)))
    cv.ellipse([cx - 5, cy - 2, cx + 5, cy + 9], 'wax', 2)
    cv.ellipse([cx - 3, cy + 1, cx + 2, cy + 6], 'wax', 3, flat=True)
    cv.line([(cx + 3, cy + 1), (cx + 4, cy + 6)], 'wax', 1, flat=True)
    for k in range(3):
        a = t + k * T / 3
        cv.px(cx + int(9 * math.cos(a)), cy + 4 + int(3 * math.sin(a)), 'wax', 3)
    cv.line([(cx - 4, cy + 9), (cx - 5, cy + 12)], 'wax', 2); cv.line([(cx + 3, cy + 9), (cx + 4, cy + 13)], 'wax', 1.5)
    cv.px(cx - 2, cy + 3, 'void', 0, flat=True); cv.px(cx + 2, cy + 3, 'void', 0, flat=True)
    cv.line([(cx - 1, cy + 6), (cx + 1, cy + 6)], 'wax', 0.5, flat=True)
    cv.line([(cx, cy - 2), (cx, cy - 1)], 'void', 1, flat=True)              # wick
    fh = 9 + int(round(2 * math.sin(t * 2)))
    cv.poly([(cx - 3, cy - 1), (cx, cy - fh), (cx + 3, cy - 1)], 'flame', 1, glow=True)
    cv.poly([(cx - 1, cy - 2), (cx, cy - fh + 3), (cx + 1, cy - 2)], 'flame', 4, glow=True)
    im = cv.finish()
    im = glow(im, cx, cy - 4, 14, (227, 154, 69), 0.35)
    if fl: im = flash(im)
    if burst:
        im = fade(im, 1 - burst); d = ImageDraw.Draw(im)
        for k in range(8):
            ang = k * T / 8; r = 4 + burst * 12
            d.point((cx + r * math.cos(ang), cy + r * math.sin(ang)), fill=(244, 197, 106, 255))
    return im


def wisp_sheet():
    return {'fly': ([wisp(k * T / 6) for k in range(6)], 8, True),
            'attack': ([wisp(0), wisp(0.5), wisp(1.0), wisp(1.5)], 10, False),
            'hurt': ([wisp(0, fl=True), wisp(0)], 10, False),
            'death': ([wisp(0, burst=k / 5) for k in range(5)], 10, False)}


# ============================================================ PAGE SWIRL
def swirl(t, fl=False, scatter=0.0, n=7):
    cv = Canvas(48, 48); base_mats(cv)
    cv.material('core', ramp(hx('44191f'), spread=0.12))
    cx, cy = 24, 24 + 2 * math.sin(t * 2)
    if scatter < 1.0:
        r0 = 6 * (1 - scatter)
        cv.ellipse([cx - r0, cy - r0, cx + r0, cy + r0], 'void', 0, flat=True)
        if r0 > 2:
            cv.ellipse([cx - r0 + 2, cy - r0 + 2, cx + r0 - 2, cy + r0 - 2], 'core', 1.5)
            cv.px(cx - 2, cy - 1, 'flame', 2, glow=True); cv.px(cx + 2, cy - 1, 'flame', 2, glow=True)
    for k in range(n):
        a = t + k * T / n
        rad = 12 + 3 * math.sin(t * 3 + k) + scatter * 14
        px = cx + math.cos(a) * rad
        py = cy + math.sin(a) * rad * 0.55 + scatter * scatter * 10
        back = math.sin(a) < 0
        page_q(cv, px, py, a + math.pi / 2 + scatter * 3 * (1 if k % 2 else -1), 0.9, tone=1.8 if back else (3.2 if k % 3 else 2.4), z=1 if back else 60)
    im = cv.finish()
    if fl: im = flash(im)
    if scatter > 0: im = fade(im, 1 - scatter * 0.8)
    return im


def swirl_sheet():
    return {'fly': ([swirl(k * T / 8) for k in range(8)], 10, True),
            'hurt': ([swirl(0, fl=True), swirl(0.3)], 10, False),
            'death': ([swirl(k * 0.4, scatter=k / 6) for k in range(6)], 12, False)}


# ============================================================ LA, the woman from outside (seated)
def stranger(state='before', breathe=0, nod=0, talk=False):
    cv = Canvas(40, 48); base_mats(cv)
    cv.material('chair', ramp(hx('662630'), spread=0.12))
    cv.material('cloak', ramp(hx('6f5f4a'), spread=0.12))
    cv.material('shawl', ramp(hx('35506b'), spread=0.12))
    cv.material('hair', ramp(hx('3f352d'), spread=0.12))
    cv.material('book', ramp(hx('44191f'), spread=0.12))
    g = 46
    cv.poly([(3, 14), (5, 12), (10, 12), (11, 14), (11, g - 8), (3, g - 8)], 'chair', 2, z=1)
    cv.line([(4, 14), (4, g - 10)], 'chair', 3.5, z=1.1, flat=True)
    for y in range(16, g - 10, 4): cv.px(7, y, 'gold', 2, z=1.1, flat=True)          # upholstery studs
    cv.rect([5, g - 16, 34, g - 9], 'chair', 1.4, z=2)
    cv.line([(5, g - 16), (34, g - 16)], 'chair', 3, z=2.1, flat=True)
    cv.rect([4, g - 9, 34, g - 7], 'wood', 2, z=3)
    cv.line([(6, g - 6), (5, g)], 'wood', 1.5, width=2, z=3); cv.line([(33, g - 6), (34, g)], 'wood', 2, width=2, z=3)
    tense = state == 'after'
    top = 8 + breathe + (-1 if tense else 0)
    lean = 0 if tense else -1
    cv.poly([(11 + lean, top + 9), (20 + lean, top + 9), (22, g - 16), (10, g - 16)], 'cloak', 2, z=10)
    cv.line([(11 + lean, top + 10), (10, g - 17)], 'cloak', 3.4, z=10.1, flat=True)
    cv.poly([(11, g - 20), (28, g - 19), (29, g - 14), (11, g - 14)], 'cloak', 2.2, z=11)
    cv.line([(12, g - 20), (28, g - 19)], 'cloak', 3.6, z=11.1, flat=True)
    cv.line([(27, g - 14), (28, g - 3)], 'cloak', 1.2, width=3, z=11)
    cv.rect([27, g - 3, 31, g - 1], 'wood', 1, z=11.2); cv.px(31, g - 3, 'wood', 3, z=11.3, flat=True)
    cv.poly([(22, g - 19), (30, g - 18), (29, g - 9), (24, g - 10)], 'cloak', 1.6, z=11.5)
    # knitted shawl with a knit pattern and fringe
    cv.poly([(9 + lean, top + 9), (22 + lean, top + 9), (23, top + 17), (16, top + 21), (9, top + 17)], 'shawl', 2.4, z=20)
    for y in range(top + 11, top + 18, 2):
        for x in range(10, 23, 2): cv.px(x + (y // 2) % 2 + lean, y, 'shawl', 1.3, z=20.1, flat=True)
    for x in range(11, 22, 2): cv.px(x, top + 19 + (1 if x > 15 else 0), 'shawl', 3.6, z=20.2, flat=True)
    # book on her lap, hands
    cv.rect([17, g - 23, 26, g - 20], 'book', 1.6, z=25, sep=True)
    cv.line([(17, g - 23), (26, g - 23)], 'book', 3.4, z=25.1, flat=True); cv.line([(26, g - 23), (26, g - 20)], 'paper', 3, z=25.1, flat=True)
    cv.px(21, g - 22, 'gold', 3, z=25.2, flat=True)
    if tense:
        cv.line([(13, top + 14), (19, g - 23)], 'cloak', 1.6, width=2, z=26); cv.line([(20, top + 13), (22, g - 24)], 'cloak', 2.4, width=2, z=26.5)
        cv.rect([19, g - 25, 23, g - 22], 'skin', 2, z=27, sep=True); cv.px(20, g - 24, 'skin', 0.5, z=27.1, flat=True); cv.px(22, g - 24, 'skin', 0.5, z=27.1, flat=True)
    else:
        cv.line([(19, top + 13), (21, g - 24)], 'cloak', 2.4, width=2, z=26.5)
        cv.rect([21, g - 24, 24, g - 23], 'skin', 3, z=27)
        cv.line([(12, top + 14), (8, g - 18)], 'cloak', 1.6, width=2, z=26); cv.px(8, g - 17, 'skin', 2, z=26.1)
    hx_, hy = 16 + lean, top - 2 + nod
    cv.ellipse([hx_ - 4, hy, hx_ + 4, hy + 9], 'skin', 2.4, z=30)
    cv.px(hx_ + 4, hy + 5, 'skin', 3.6, z=30.2, flat=True)
    cv.poly([(hx_ - 5, hy + 3), (hx_ - 4, hy - 1), (hx_ + 2, hy - 2), (hx_ + 4, hy), (hx_ + 4, hy + 2), (hx_ - 1, hy + 1), (hx_ - 2, hy + 10), (hx_ - 5, hy + 9)], 'hair', 2, z=31)
    cv.ellipse([hx_ - 8, hy - 1, hx_ - 3, hy + 4], 'hair', 2, z=31.1)
    cv.px(hx_ - 6, hy, 'bone', 1.5, z=31.2, flat=True); cv.px(hx_ - 3, hy - 1, 'bone', 1.5, z=31.2, flat=True); cv.px(hx_ - 1, hy - 1, 'bone', 2, z=31.2, flat=True)
    if tense:
        cv.px(hx_ + 1, hy + 4, 'void', 0, z=31.3, flat=True); cv.line([(hx_ + 1, hy + 7), (hx_ + 3, hy + 7)], 'skin', 0.5, z=31.3, flat=True)
    else:
        cv.px(hx_ + 3, hy + 4, 'void', 0, z=31.3, flat=True); cv.px(hx_ + 2, hy + 7, 'skin', 0.6, z=31.3, flat=True); cv.px(hx_ + 3, hy + 6, 'skin', 0.6, z=31.3, flat=True)
        if talk: cv.px(hx_ + 3, hy + 7, 'void', 1, z=31.3, flat=True)
    out = cv.finish()
    if not tense: out = glow(out, 26, 18, 30, (244, 197, 106), 0.10)
    return out


def stranger_sheet():
    S = stranger
    return {'idle': ([S('before'), S('before'), S('before', breathe=1), S('before', breathe=1)], 2, True),
            'idle_after': ([S('after'), S('after'), S('after', breathe=1), S('after')], 4, True),
            'talk': ([S('before'), S('before', nod=1, talk=True)], 4, True),
            'talk_after': ([S('after'), S('after', nod=1)], 4, True)}


if __name__ == '__main__':
    out = sys.argv[1]
    write_sheet(archivist_sheet(), 96, 112, [48, 110], f'{out}/enemies/archivist/archivist'); print('archivist')
    write_sheet(singer_sheet(), 96, 112, [48, 110], f'{out}/enemies/singer/singer'); print('singer')
    write_sheet(warden_sheet(), 128, 112, [56, 110], f'{out}/enemies/bell_warden/bell_warden'); print('bell_warden')
    write_sheet(wisp_sheet(), 32, 32, [16, 16], f'{out}/enemies/candle_wisp/candle_wisp'); print('candle_wisp')
    write_sheet(swirl_sheet(), 48, 48, [24, 24], f'{out}/enemies/page_swirl/page_swirl'); print('page_swirl')
    write_sheet(stranger_sheet(), 40, 48, [20, 46], f'{out}/npc/stranger/stranger'); print('stranger')
