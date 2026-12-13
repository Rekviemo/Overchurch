"""The great bell of the bell tower arena (bell_top), drawn by hand-tuned rules instead of the old trapezoid.

Real bell profile (dome, shoulder, waist, flaring sound bow, thick lip), bronze shaded as a turned metal body
lit from the upper left (rim shadow, highlight band, specular streak, reflected light on the far side),
embossed rings, an inscription band, green patina runs, the clapper under the lip and a wooden headstock.
usage: py great_bell.py <assets/sprites>      -> props/bell_tower/great_bell.png (140x130, hang point top centre)
"""
import math, os, random, sys
import numpy as np
from PIL import Image

W, H = 140, 130
CX = 70
OL = (25, 20, 23)
BR = [(36, 26, 20), (72, 50, 31), (112, 78, 42), (156, 115, 58), (196, 156, 84), (234, 204, 138)]
PAT = [(58, 66, 52), (84, 96, 72)]
WOOD = [(46, 32, 26), (74, 52, 38), (104, 76, 54)]
IRON = [(40, 40, 46), (70, 72, 80), (110, 112, 120)]

TOP, LIP = 26, 118          # bell body rows: dome top .. lip bottom
rnd = random.Random(7)
a = np.zeros((H, W, 4), np.uint8)


def put(x, y, c):
    if 0 <= x < W and 0 <= y < H: a[y, x] = (*c, 255)


def half(y):
    """Half-width of the bell at row y (profile of a church bell)."""
    t = (y - TOP) / (LIP - TOP)
    if t < 0: return 0
    if t < 0.07:                                  # dome
        k = t / 0.07; return 21 + 9 * math.sqrt(k * (2 - k))
    if t < 0.58:                                  # waist, very slightly concave then widening
        k = (t - 0.07) / 0.51; return 30 + 5.5 * k ** 1.6
    if t < 0.93:                                  # sound bow flare
        k = (t - 0.58) / 0.35; return 35.5 + 22 * k ** 2.1
    k = (t - 0.93) / 0.07; return 57.5 + 4 * math.sin(k * math.pi / 2)   # lip


RINGS = {0.075: 1, 0.13: 0, 0.50: 1, 0.575: 1, 0.86: 1, 0.905: 0}   # t -> raised (1) or fine (0)


def tone(u, x, y):
    """Bronze ramp index for a point at normalised horizontal position u (-1 left .. 1 right)."""
    if u < -0.86: base = 2
    elif u < -0.62: base = 3
    elif u < -0.40: base = 4
    elif u < -0.33: base = 5
    elif u < 0.12: base = 3
    elif u < 0.52: base = 2
    elif u < 0.86: base = 1
    else: base = 2                       # reflected light on the far rim
    return max(0, min(5, base))


# --- body
rows = range(TOP, LIP + 1)
for y in rows:
    w = half(y)
    if w <= 0: continue
    for x in range(int(CX - w), int(CX + w) + 1):
        u = (x - CX) / w
        if abs(u) > 1: continue
        t = (y - TOP) / (LIP - TOP)
        c = BR[tone(u, x, y)]
        if t < 0.06:            # the dome catches more light on top
            c = BR[min(5, tone(u, x, y) + 1)]
        put(x, y, c)

# --- embossed rings: a lit row over a shadow row, following the profile
for t, raised in RINGS.items():
    y = int(round(TOP + t * (LIP - TOP)))
    w = half(y)
    for x in range(int(CX - w) + 1, int(CX + w)):
        u = (x - CX) / w
        lit = BR[min(5, tone(u, x, y) + 1)]
        dark = BR[max(0, tone(u, x, y) - 2)]
        put(x, y, lit)
        if raised: put(x, y + 1, dark)
    # rings stick out past the silhouette by a pixel
    if raised:
        put(int(CX - w) - 1, y, BR[2]); put(int(CX + w) + 1, y, BR[1])

# --- inscription band between the waist rings: little cast letters
y0 = int(TOP + 0.50 * (LIP - TOP)) + 3
y1 = int(TOP + 0.575 * (LIP - TOP)) - 1
glyphs = ['.x.', 'x.x', 'xxx', 'x..', '.xx', 'xx.', 'x.x']
x = int(CX - half(y0) * 0.78)
while x < CX + half(y0) * 0.78 - 3:
    g = rnd.choice(glyphs)
    for gy in range(y0, y1):
        for k, ch in enumerate(g):
            if ch == 'x' and (gy - y0) % 2 == 0:
                u = (x + k - CX) / half(gy)
                put(x + k, gy, BR[max(0, tone(u, x + k, gy) - 2)])
    x += 4 + rnd.randint(0, 1)

# --- the old crack the Warden will finish off (thin, dark, with a lit lower edge)
cx, cy = CX + 14, LIP - 1
for k in range(26):
    put(cx, cy, OL)
    u = (cx + 1 - CX) / max(1, half(cy)); put(cx + 1, cy, BR[max(0, tone(u, cx + 1, cy) + 1)])
    cy -= 1
    if k % 4 == 1: cx += rnd.choice((-1, 1))

# --- patina runs under the rings (only on the darker, shaded side and the waist)
for _ in range(7):
    t = rnd.choice([0.13, 0.575, 0.905])
    y = int(TOP + t * (LIP - TOP)) + 2
    w = half(y)
    x = int(CX + rnd.uniform(0.15, 0.85) * w)
    for k in range(rnd.randint(2, 5)):
        if a[y + k, x, 3]: put(x, y + k, PAT[0] if (x - CX) > 0 else PAT[1])

# --- lip: thick rolled edge with a lit top line, and the clapper peeking below
yl = LIP
w = half(yl)
for x in range(int(CX - w), int(CX + w) + 1):
    u = (x - CX) / w
    put(x, yl - 2, BR[min(5, tone(u, x, yl) + 1)])
    put(x, yl, BR[max(0, tone(u, x, yl) - 1)])
for y in range(LIP + 1, LIP + 7):                    # clapper ball
    r = 4 - abs(y - (LIP + 3)) * 0.8
    for x in range(int(CX - r), int(CX + r) + 1):
        put(x, y, IRON[2] if x < CX - 1 and y < LIP + 4 else IRON[1] if x < CX + 1 else IRON[0])

# --- crown: three cast loops (canons) on the dome
for lx, ly, r in ((CX, TOP - 6, 4), (CX - 8, TOP - 3, 3), (CX + 8, TOP - 3, 3)):
    for ang in range(0, 360, 6):
        x = int(round(lx + r * math.cos(math.radians(ang)))); y = int(round(ly + r * 0.9 * math.sin(math.radians(ang))))
        if y <= TOP + 1:
            put(x, y, BR[4] if x < lx else BR[2])
# --- headstock: an oak beam the bell hangs from, with iron straps over the canons
for y in range(4, 13):
    for x in range(22, 118):
        c = WOOD[2] if y == 5 else WOOD[0] if y >= 11 else WOOD[1]
        if (x * 7 + y * 3) % 23 == 0 and 6 < y < 11: c = WOOD[0]          # grain
        put(x, y, c)
for sx in (CX - 10, CX + 9):
    for y in range(3, TOP - 1):
        put(sx, y, IRON[2] if y < 6 else IRON[1]); put(sx + 1, y, IRON[0])
    for y in (5, 10): put(sx, y, IRON[2]); put(sx + 1, y, IRON[2])     # rivets
for y in range(0, 4):                                  # the iron hanger up to the tower beam
    put(CX - 1, y, IRON[1]); put(CX, y, IRON[2]); put(CX + 1, y, IRON[0])

# --- 1 px outline around everything
al = a[..., 3] > 0
edge = np.zeros_like(al)
for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
    edge |= np.roll(np.roll(al, dy, 0), dx, 1)
edge &= ~al
a[edge] = (*OL, 255)

if __name__ == '__main__':
    out = os.path.join(sys.argv[1], 'props', 'bell_tower', 'great_bell.png')
    Image.fromarray(a, 'RGBA').save(out)
    print(out)
