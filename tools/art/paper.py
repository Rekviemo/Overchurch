"""Бумага и книги для текста: дневник путника (разворот) и листы писаний по категориям.

python3 tools/art/paper.py   ->  assets/ui/paper/*.png

Размеры согласованы с кодом (scripts/ui/paper.gd, scripts/ui/journal.gd):
  book.png              576x328  — раскрытый дневник
  <cat>.png             448x280  — лист писания при чтении в мире
  <cat>_page.png        240x264  — тот же лист, вложенный в дневник
  plate.png             228x112  — рамка-гравюра для анимации способности
Категории: chronicle prophecy cipher paradox revelation apocrypha blank parable
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'ui', 'paper')


def hx(s):
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)


# Бумага (тёплые тона) + цвета из общей палитры GDD 11.1.
P = {
    'p0': hx('efe3c4'), 'p1': hx('e3d3ae'), 'p2': hx('d2bf95'), 'p3': hx('b9a378'),
    'p4': hx('94805a'), 'p5': hx('6b5a3e'),
    'w0': hx('ece8dc'), 'w1': hx('dcd6c6'), 'w2': hx('c4bca8'),  # выцветшая
    'ink': hx('2a1f16'), 'ink2': hx('4a3a2a'),
    'rule': hx('a9b4bb'), 'red': hx('9c4038'), 'red2': hx('7a2f2b'),
    'K': hx('0d0c11'), 'D': hx('1c1a23'),
    'R0': hx('2a1117'), 'R1': hx('44191f'), 'R2': hx('662630'), 'R3': hx('8a3a3f'),
    'Y0': hx('4a3b22'), 'Y1': hx('7a6236'), 'Y2': hx('a88a4e'), 'Y3': hx('d1b574'),
    'B0': hx('0f1622'), 'B1': hx('172233'), 'B2': hx('23334a'), 'B3': hx('35506b'), 'B4': hx('56778f'),
    'M0': hx('2b241f'), 'M1': hx('3f352d'), 'M2': hx('564939'), 'M3': hx('6f5f4a'),
    'V0': hx('1d1418'), 'V1': hx('2b1c20'), 'V2': hx('3a262a'),  # тёмный пергамент
}
CLEAR = (0, 0, 0, 0)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def noise_paper(w, h, tones, rnd, grain=0.18, vignette=0.55, blotch=6):
    """Бумага: базовый тон, пятна, зерно и затемнённые края. tones — от светлого к тёмному."""
    a = np.zeros((h, w, 4), np.uint8)
    yy, xx = np.mgrid[0:h, 0:w]
    # Расстояние до края (0 у края, 1 в середине).
    edge = np.minimum(np.minimum(xx, w - 1 - xx) / (w * 0.5), np.minimum(yy, h - 1 - yy) / (h * 0.5))
    edge = np.clip(edge * 3.0, 0, 1)
    v = (1.0 - edge) * vignette
    # Крупные пятна.
    for _ in range(blotch):
        cx, cy = rnd.uniform(0, w), rnd.uniform(0, h)
        r = rnd.uniform(min(w, h) * 0.15, min(w, h) * 0.45)
        d = np.sqrt((xx - cx) ** 2 + ((yy - cy) * 1.3) ** 2) / r
        v += np.clip(1 - d, 0, 1) ** 2 * rnd.uniform(0.12, 0.3)
    # Зерно (упорядоченный шум — чтобы смотрелось пиксельно).
    g = np.array([[rnd.random() for _ in range(w)] for _ in range(h)])
    v += (g - 0.5) * grain
    n = len(tones) - 1
    idx = np.clip((v * n).round().astype(int), 0, n)
    pal = np.array(tones, np.uint8)
    a[:] = pal[idx]
    return a


def speckle(a, rnd, n, cols, mask=None):
    h, w = a.shape[:2]
    for _ in range(n):
        x, y = rnd.randrange(w), rnd.randrange(h)
        if a[y, x, 3] == 0 or (mask is not None and not mask[y, x]):
            continue
        a[y, x] = rnd.choice(cols)


def stain_ring(a, cx, cy, r, col, rnd, alpha=1.0):
    h, w = a.shape[:2]
    for ang in range(0, 360, 2):
        rr = r + rnd.uniform(-1.2, 1.2)
        x = int(cx + math.cos(math.radians(ang)) * rr)
        y = int(cy + math.sin(math.radians(ang)) * rr * 0.85)
        if 0 <= x < w and 0 <= y < h and a[y, x, 3] and rnd.random() < alpha:
            a[y, x] = col


def outline_alpha(a, col):
    op = a[..., 3] > 0
    n = np.zeros_like(op)
    n[1:, :] |= op[:-1, :]
    n[:-1, :] |= op[1:, :]
    n[:, 1:] |= op[:, :-1]
    n[:, :-1] |= op[:, 1:]
    inner = op & ~(np.roll(op, 1, 0) & np.roll(op, -1, 0) & np.roll(op, 1, 1) & np.roll(op, -1, 1))
    a[inner] = col
    return a


def torn_mask(w, h, rnd, depth=4, step=3, sides='lrtb'):
    m = np.ones((h, w), bool)
    def walk(length):
        out, v = [], rnd.uniform(0, depth)
        for i in range(length):
            if i % step == 0:
                v = max(0, min(depth, v + rnd.uniform(-1.6, 1.6)))
            out.append(int(v))
        return out
    if 't' in sides:
        for x, d in enumerate(walk(w)):
            m[:d, x] = False
    if 'b' in sides:
        for x, d in enumerate(walk(w)):
            m[h - d:, x] = False
    if 'l' in sides:
        for y, d in enumerate(walk(h)):
            m[y, :d] = False
    if 'r' in sides:
        for y, d in enumerate(walk(h)):
            m[y, w - d:] = False
    return m


def rings_sigil(d, cx, cy, r, col, width=1):
    """Знак трёх колец (три печати) — общий символ игры."""
    for dx in (-r * 0.9, 0, r * 0.9):
        x = cx + dx
        d.ellipse([x - r, cy - r, x + r, cy + r], outline=col, width=width)


def hline_dither(d, x0, x1, y, col, gap=0):
    for x in range(x0, x1):
        if gap == 0 or (x // gap) % 2 == 0:
            d.point((x, y), col)


def drop_shadow(img, off=(3, 3), col=(0, 0, 0, 110)):
    a = np.array(img)
    sh = np.zeros_like(a)
    m = a[..., 3] > 0
    sh[m] = col
    sh = np.roll(np.roll(sh, off[1], 0), off[0], 1)
    base = Image.fromarray(sh)
    base.alpha_composite(img)
    return base


# ------------------------------------------------------------------ листы писаний

def sheet_chronicle(w, h, rnd):
    """Летопись: амбарная книга — линовка, красное двойное поле, номер записи, проколы."""
    a = noise_paper(w, h, [P['p0'], P['p1'], P['p2'], P['p3']], rnd)
    m = torn_mask(w, h, rnd, depth=2, step=5, sides='r')
    img = Image.fromarray(a)
    d = ImageDraw.Draw(img)
    top = 34 if h > 200 else 30
    for y in range(top, h - 10, 12):
        hline_dither(d, 6, w - 6, y, P['rule'])
    d.line([(6, top - 6), (w - 6, top - 6)], fill=P['ink2'])
    d.line([(6, top - 4), (w - 6, top - 4)], fill=P['ink2'])
    for x in (28, 31):
        d.line([(x, 4), (x, h - 5)], fill=P['red'])
    # Проколы переплёта.
    for y in range(h // 6, h, h // 3):
        d.ellipse([10, y - 3, 16, y + 3], fill=P['p4'], outline=P['p5'])
        d.point((12, y - 1), P['M1'])
    # Номер записи в углу — штрихи.
    d.rectangle([w - 36, 8, w - 10, 20], outline=P['red2'])
    for i in range(4):
        d.line([(w - 32 + i * 5, 11), (w - 30 + i * 5, 17)], fill=P['red2'])
    a = np.array(img)
    speckle(a, rnd, w * h // 60, [P['p3'], P['p4']])
    stain_ring(a, w * 0.78, h * 0.72, min(w, h) * 0.13, P['p3'], rnd, 0.7)
    a[~m] = CLEAR
    return outline_alpha(a, P['p5'])


def sheet_prophecy(w, h, rnd):
    """Пророчество: свиток на двух деревянных валиках."""
    img = Image.new('RGBA', (w, h), CLEAR)
    rh = 14  # высота валика
    body = noise_paper(w - 24, h - 2 * rh + 6, [P['p0'], P['p1'], P['p2'], P['p3']], rnd, vignette=0.7)
    # Волнистые боковые края.
    bh, bw = body.shape[:2]
    for y in range(bh):
        cut = int(1.5 + 1.5 * math.sin(y / 9.0))
        body[y, :cut] = CLEAR
        body[y, bw - cut:] = CLEAR
    bimg = Image.fromarray(outline_alpha(body, P['p5']))
    img.alpha_composite(bimg, (12, rh - 3))
    d = ImageDraw.Draw(img)
    # Тени от валиков на бумаге.
    for i, col in enumerate([P['p4'], P['p3']]):
        d.line([(15, rh - 2 + i), (w - 16, rh - 2 + i)], fill=col)
        d.line([(15, h - rh + 1 - i), (w - 16, h - rh + 1 - i)], fill=col)
    for y0 in (0, h - rh):
        d.rounded_rectangle([6, y0 + 1, w - 7, y0 + rh - 2], radius=5, fill=P['M2'], outline=P['M0'])
        d.line([(10, y0 + 3), (w - 11, y0 + 3)], fill=P['M3'])
        d.line([(10, y0 + rh - 4), (w - 11, y0 + rh - 4)], fill=P['M1'])
        for x in (0, w - 9):  # набалдашники
            d.ellipse([x, y0, x + 8, y0 + rh - 1], fill=P['Y1'], outline=P['Y0'])
            d.point((x + 3, y0 + 3), P['Y3'])
            d.point((x + 2, y0 + 4), P['Y2'])
    # Виньетка внизу свитка.
    cy = h - rh - 9
    d.line([(w // 2 - 50, cy), (w // 2 - 8, cy)], fill=P['Y1'])
    d.line([(w // 2 + 8, cy), (w // 2 + 50, cy)], fill=P['Y1'])
    d.polygon([(w // 2, cy - 4), (w // 2 + 4, cy), (w // 2, cy + 4), (w // 2 - 4, cy)], outline=P['Y1'], fill=P['Y2'])
    a = np.array(img)
    speckle(a, rnd, w * h // 70, [P['p3'], P['p4']], mask=None)
    return a


def sheet_cipher(w, h, rnd):
    """Шифр: карточка каталога — клетка, срезанный угол, отверстие, красная печать трёх колец."""
    a = noise_paper(w, h, [P['w0'], P['p0'], P['p1'], P['p2']], rnd, grain=0.12, vignette=0.4)
    img = Image.fromarray(a)
    d = ImageDraw.Draw(img)
    for x in range(8, w - 4, 8):
        for y in range(8, h - 4, 2):
            d.point((x, y), P['rule'])
    for y in range(8, h - 4, 8):
        for x in range(8, w - 4, 2):
            d.point((x, y), P['rule'])
    d.rectangle([4, 4, w - 5, 26], outline=P['B2'])
    d.line([(4, 27), (w - 5, 27)], fill=P['B2'])
    # Отверстие под стержень каталога.
    d.ellipse([w // 2 - 5, h - 16, w // 2 + 5, h - 8], fill=P['M1'], outline=P['p4'])
    d.line([(w // 2 - 3, h - 14), (w // 2 + 3, h - 14)], fill=P['K'])
    # Печать.
    sx, sy = w - 36, h - 40
    rings_sigil(d, sx, sy, 9, P['red'], 1)
    d.ellipse([sx - 22, sy - 14, sx + 22, sy + 14], outline=P['red'])
    a = np.array(img)
    # Пропуски краски в печати.
    for _ in range(40):
        x, y = sx + rnd.randint(-22, 22), sy + rnd.randint(-14, 14)
        if tuple(a[y, x]) == P['red']:
            a[y, x] = P['p1']
    # Срезанный угол.
    for y in range(12):
        a[y, w - 12 + y:] = CLEAR
    speckle(a, rnd, w * h // 120, [P['p2'], P['p3']])
    return outline_alpha(a, P['p4'])


def sheet_paradox(w, h, rnd):
    """Парадокс: вырванный лист с подпалинами по краю."""
    a = noise_paper(w, h, [P['p0'], P['p1'], P['p2'], P['p3'], P['p4']], rnd, vignette=0.4)
    m = torn_mask(w, h, rnd, depth=6, step=2)
    # Обожжённые углы.
    yy, xx = np.mgrid[0:h, 0:w]
    burn = np.zeros((h, w))
    for cx, cy, r in ((w, 0, min(w, h) * 0.3), (0, h, min(w, h) * 0.3)):
        burn = np.maximum(burn, 1 - np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / r)
    burn += (np.array([[rnd.random() for _ in range(w)] for _ in range(h)]) - 0.5) * 0.25
    a[burn > 0.55] = CLEAR
    a[(burn > 0.42) & (burn <= 0.55)] = P['K']
    a[(burn > 0.30) & (burn <= 0.42)] = P['M1']
    a[(burn > 0.18) & (burn <= 0.30)] = P['p4']
    a[~m] = CLEAR
    img = Image.fromarray(a)
    d = ImageDraw.Draw(img)
    a = np.array(img)
    speckle(a, rnd, w * h // 50, [P['p3'], P['p4'], P['M2']])
    return outline_alpha(a, P['M1'])


def sheet_revelation(w, h, rnd):
    """Откровение: тёмный пергамент с золотой рамкой и знаком трёх колец."""
    a = noise_paper(w, h, [P['V2'], P['V1'], P['V0']], rnd, grain=0.2, vignette=0.5, blotch=4)
    img = Image.fromarray(a)
    d = ImageDraw.Draw(img)
    d.rectangle([3, 3, w - 4, h - 4], outline=P['Y1'])
    d.rectangle([6, 6, w - 7, h - 7], outline=P['Y2'])
    d.rectangle([8, 8, w - 9, h - 9], outline=P['Y0'])
    # Угловые узлы.
    for cx, cy in ((7, 7), (w - 8, 7), (7, h - 8), (w - 8, h - 8)):
        d.rectangle([cx - 5, cy - 5, cx + 5, cy + 5], fill=P['V0'], outline=P['Y2'])
        d.rectangle([cx - 2, cy - 2, cx + 2, cy + 2], outline=P['Y3'])
        d.point((cx, cy), P['Y3'])
    # Точечный орнамент по рамке.
    for x in range(20, w - 20, 6):
        d.point((x, 5), P['Y1'])
        d.point((x, h - 6), P['Y1'])
    for y in range(20, h - 20, 6):
        d.point((5, y), P['Y1'])
        d.point((w - 6, y), P['Y1'])
    rings_sigil(d, w // 2, 20, 5, P['Y3'])
    d.line([(w // 2 - 60, 20), (w // 2 - 15, 20)], fill=P['Y1'])
    d.line([(w // 2 + 15, 20), (w // 2 + 60, 20)], fill=P['Y1'])
    a = np.array(img)
    speckle(a, rnd, w * h // 90, [P['Y0'], P['R0']])
    return a


def sheet_apocrypha(w, h, rnd):
    """Апокриф: сложенное вчетверо письмо — сгибы, загнутый угол, сургуч."""
    a = noise_paper(w, h, [P['p1'], P['p2'], P['p3'], P['p4']], rnd, vignette=0.5, blotch=8)
    img = Image.fromarray(a)
    d = ImageDraw.Draw(img)
    # Сгибы: светлая и тёмная линия рядом.
    cx, cy = w // 2, h // 2
    d.line([(cx, 0), (cx, h)], fill=P['p0'])
    d.line([(cx + 1, 0), (cx + 1, h)], fill=P['p4'])
    d.line([(0, cy), (w, cy)], fill=P['p0'])
    d.line([(0, cy + 1), (w, cy + 1)], fill=P['p4'])
    a = np.array(img)
    stain_ring(a, w * 0.25, h * 0.75, min(w, h) * 0.12, P['p4'], rnd)
    stain_ring(a, w * 0.28, h * 0.72, min(w, h) * 0.09, P['p3'], rnd, 0.6)
    speckle(a, rnd, w * h // 55, [P['p3'], P['p4'], P['p5']])
    # Загнутый угол справа сверху.
    f = 18
    for y in range(f):
        for x in range(w - f + y, w):
            a[y, x] = CLEAR
        for x in range(w - f, w - f + y):
            a[y, x] = P['p2'] if (x + y) % 5 else P['p3']
    img = Image.fromarray(a)
    d = ImageDraw.Draw(img)
    d.line([(w - f, 0), (w - 1, f - 1)], fill=P['p5'])
    d.line([(w - f, 0), (w - f, f - 1)], fill=P['p4'])
    d.line([(w - f, f - 1), (w - 1, f - 1)], fill=P['p4'])
    # Сургучная печать с оттиском трёх колец.
    sx, sy = w - 32, h - 28
    d.ellipse([sx - 13, sy - 12, sx + 13, sy + 12], fill=P['R2'], outline=P['R0'])
    d.ellipse([sx - 15, sy - 7, sx - 8, sy + 2], fill=P['R2'])
    d.ellipse([sx + 8, sy + 2, sx + 14, sy + 9], fill=P['R2'])
    rings_sigil(d, sx, sy, 4, P['R1'])
    d.point((sx - 6, sy - 7), P['R3'])
    d.point((sx - 5, sy - 8), P['R3'])
    a = np.array(img)
    return outline_alpha(a, P['p5'])


def sheet_blank(w, h, rnd):
    """Пустой лист: выцветший, в пыли, едва видная старая линовка."""
    a = noise_paper(w, h, [P['w0'], P['w1'], P['w2']], rnd, grain=0.1, vignette=0.45, blotch=3)
    img = Image.fromarray(a)
    d = ImageDraw.Draw(img)
    for y in range(36, h - 10, 12):
        for x in range(10, w - 10):
            if rnd.random() < 0.25:
                d.point((x, y), P['w2'])
    a = np.array(img)
    speckle(a, rnd, w * h // 25, [P['w2'], P['p2'], P['w1']])
    m = torn_mask(w, h, rnd, depth=2, step=6, sides='b')
    a[~m] = CLEAR
    return outline_alpha(a, P['p3'])


def sheet_parable(w, h, rnd):
    """Притча (и всё прочее): страница книги — тонкая рамка, заставка, номер страницы."""
    a = noise_paper(w, h, [P['p0'], P['p1'], P['p2'], P['p3']], rnd, vignette=0.45)
    img = Image.fromarray(a)
    d = ImageDraw.Draw(img)
    d.rectangle([7, 7, w - 8, h - 8], outline=P['p4'])
    # Заставка: плетёная полоска.
    for x in range(12, w - 12, 6):
        d.arc([x, 10, x + 6, 16], 0, 180, fill=P['R2'])
        d.arc([x + 3, 10, x + 9, 16], 180, 360, fill=P['Y1'])
    # Номер страницы точками внизу.
    for i in range(3):
        d.point((w // 2 - 3 + i * 3, h - 12), P['ink2'])
    a = np.array(img)
    speckle(a, rnd, w * h // 80, [P['p3'], P['p4']])
    return outline_alpha(a, P['p5'])


SHEETS = {
    'chronicle': sheet_chronicle, 'prophecy': sheet_prophecy, 'cipher': sheet_cipher,
    'paradox': sheet_paradox, 'revelation': sheet_revelation, 'apocrypha': sheet_apocrypha,
    'blank': sheet_blank, 'parable': sheet_parable,
}


# ------------------------------------------------------------------ дневник

def book(w=576, h=328):
    """Раскрытый дневник: кожаный переплёт, две страницы, корешок, закладка-лента, медные уголки."""
    rnd = random.Random(7)
    img = Image.new('RGBA', (w, h), CLEAR)
    d = ImageDraw.Draw(img)
    # Переплёт.
    cov = noise_paper(w, h - 4, [P['R2'], P['R1'], P['R0'], P['V0']], rnd, grain=0.22, vignette=0.7, blotch=5)
    cimg = Image.fromarray(cov)
    cm = Image.new('L', (w, h - 4), 0)
    ImageDraw.Draw(cm).rounded_rectangle([0, 0, w - 1, h - 5], radius=6, fill=255)
    img.paste(cimg, (0, 2), cm)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 2, w - 1, h - 3], radius=6, outline=P['K'])
    d.rounded_rectangle([3, 5, w - 4, h - 6], radius=5, outline=P['R3'])
    # Тиснение по переплёту — пунктир.
    for x in range(10, w - 10, 3):
        d.point((x, 7), P['R0'])
        d.point((x, h - 8), P['R0'])
    # Медные уголки.
    for cx, cy, sx, sy in ((0, 2, 1, 1), (w - 1, 2, -1, 1), (0, h - 3, 1, -1), (w - 1, h - 3, -1, -1)):
        pts = [(cx, cy), (cx + sx * 18, cy), (cx, cy + sy * 18)]
        d.polygon(pts, fill=P['Y1'], outline=P['Y0'])
        d.line([(cx + sx * 3, cy + sy * 2), (cx + sx * 12, cy + sy * 2)], fill=P['Y3'])
        d.point((cx + sx * 5, cy + sy * 5), P['Y0'])
    # Толща страниц снизу (по краю).
    pl, pr, pt, pb = 12, w - 12, 10, h - 14
    for i in range(5):
        y = pb + i
        col = P['p2'] if i % 2 == 0 else P['p4']
        d.line([(pl + 2 + i, y), (w // 2 - 6, y)], fill=col)
        d.line([(w // 2 + 6, y), (pr - 2 - i, y)], fill=col)
    # Страницы.
    for x0, x1, flip in ((pl, w // 2 - 2, False), (w // 2 + 2, pr, True)):
        pw, ph = x1 - x0, pb - pt
        page = noise_paper(pw, ph, [P['p0'], P['p1'], P['p2'], P['p3']], rnd, vignette=0.4, blotch=5)
        # Тень к корешку.
        for i in range(14):
            t = (14 - i) / 14.0
            col_idx = 3 if t > 0.75 else (2 if t > 0.45 else 1)
            xs = pw - 1 - i if not flip else i
            col = [P['p0'], P['p1'], P['p2'], P['p3']][col_idx]
            for y in range(ph):
                if (y + i) % 2 == 0 or t > 0.5:
                    page[y, xs] = col
        speckle(page, rnd, pw * ph // 90, [P['p2'], P['p3']])
        img.alpha_composite(Image.fromarray(page), (x0, pt))
    d = ImageDraw.Draw(img)
    d.rectangle([pl, pt, w // 2 - 3, pb - 1], outline=P['p4'])
    d.rectangle([w // 2 + 2, pt, pr - 1, pb - 1], outline=P['p4'])
    # Корешок.
    d.line([(w // 2 - 2, pt - 2), (w // 2 - 2, pb + 4)], fill=P['M1'])
    d.line([(w // 2 - 1, pt - 2), (w // 2 - 1, pb + 5)], fill=P['K'])
    d.line([(w // 2, pt - 2), (w // 2, pb + 5)], fill=P['K'])
    d.line([(w // 2 + 1, pt - 2), (w // 2 + 1, pb + 4)], fill=P['M1'])
    # Прошивка у корешка.
    for y in range(pt + 10, pb - 6, 16):
        d.line([(w // 2 - 4, y), (w // 2 + 3, y + 2)], fill=P['M2'])
    # Закладка-лента с правой страницы вниз за край.
    bx = w - 26
    d.rectangle([bx, pt - 4, bx + 7, pb + 18], fill=P['R2'])
    d.line([(bx, pt - 4), (bx, pb + 18)], fill=P['R1'])
    d.line([(bx + 7, pt - 4), (bx + 7, pb + 18)], fill=P['R1'])
    d.line([(bx + 2, pt - 4), (bx + 2, pb + 16)], fill=P['R3'])
    d.polygon([(bx, pb + 18), (bx + 3, pb + 14), (bx + 7, pb + 18), (bx + 7, pb + 23), (bx + 3, pb + 19), (bx, pb + 23)], fill=P['R2'])
    # Виньетки по углам страниц.
    for x, y in ((pl + 6, pt + 5), (w // 2 + 9, pt + 5)):
        d.line([(x, y), (x + 14, y)], fill=P['Y1'])
        d.line([(x, y), (x, y + 10)], fill=P['Y1'])
        d.point((x + 2, y + 2), P['R2'])
    for x, y in ((w // 2 - 9, pb - 6), (pr - 7, pb - 6)):
        d.line([(x - 14, y), (x, y)], fill=P['Y1'])
        d.line([(x, y - 10), (x, y)], fill=P['Y1'])
        d.point((x - 2, y - 2), P['R2'])
    return img


def plate(w=228, h=112):
    """Рамка для анимации способности: тёмная гравюра в чернильной рамке с уголками."""
    rnd = random.Random(3)
    a = noise_paper(w, h, [P['B4'], P['B3'], P['B2'], P['B1']], rnd, grain=0.14, vignette=0.9, blotch=2)
    img = Image.fromarray(a)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], outline=P['ink'])
    d.rectangle([1, 1, w - 2, h - 2], outline=P['Y1'])
    d.rectangle([3, 3, w - 4, h - 4], outline=P['Y0'])
    for cx, cy in ((3, 3), (w - 4, 3), (3, h - 4), (w - 4, h - 4)):
        d.rectangle([cx - 2, cy - 2, cx + 2, cy + 2], fill=P['Y2'], outline=P['ink'])
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    book().save(os.path.join(OUT, 'book.png'))
    plate().save(os.path.join(OUT, 'plate.png'))
    for i, (name, fn) in enumerate(SHEETS.items()):
        for suffix, (w, h) in (('', (448, 280)), ('_page', (240, 264))):
            a = fn(w, h, random.Random(100 + i))
            Image.fromarray(a).save(os.path.join(OUT, name + suffix + '.png'))
    print('paper ->', OUT)


if __name__ == '__main__':
    main()
