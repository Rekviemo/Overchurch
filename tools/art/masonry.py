"""Detailed pixel-art masonry: irregular ashlar courses, per-block shade, bevels, chips, cracks, damp streaks."""
import numpy as np

def rich_stone(w, h, ramp, seed=0, course=(7, 11), block=(10, 26), streaks=True, moss=None):
    """ramp: list of RGBA from darkest (mortar) to lightest; len >= 5. Returns HxWx4 uint8."""
    r = np.random.default_rng(seed)
    n = len(ramp)
    S = np.zeros((h, w), np.int16)            # shade index map
    y = 0
    while y < h:
        hc = int(r.integers(*course))
        x = -int(r.integers(0, block[1]))
        while x < w:
            bw = int(r.integers(*block))
            x0, x1, y0, y1 = max(0, x + 1), min(w, x + bw), y + 1, min(h, y + hc)
            if x0 < x1 and y0 < y1:
                base = int(r.choice([2, 2, 3, 3, 3, 4] if n > 5 else [2, 2, 3]))
                base = min(base, n - 2)
                S[y0:y1, x0:x1] = base
                S[y0, x0:x1] = base + 1                      # lit top bevel
                S[y0:y1, x0] = np.maximum(S[y0:y1, x0], base + 1) if x0 == x + 1 else S[y0:y1, x0]
                S[y1 - 1, x0:x1] = base - 1                  # shaded bottom
                S[y0:y1, x1 - 1] = base - 1                  # shaded right
                for _ in range(int((x1 - x0) * (y1 - y0) / 18)):   # pitting
                    px, py = r.integers(x0, x1), r.integers(y0, y1)
                    S[py, px] = base - 1 if r.random() < .75 else base + 1
                for cx, cy in ((x0, y0), (x1 - 1, y0), (x0, y1 - 1), (x1 - 1, y1 - 1)):  # chipped corners
                    if r.random() < .45: S[cy, cx] = 0
                if r.random() < .12:                          # crack
                    cx, cy = int(r.integers(x0 + 2, max(x0 + 3, x1 - 2))), y0
                    while cy < y1:
                        S[cy, min(max(cx, x0), x1 - 1)] = 1; cy += 1; cx += int(r.integers(-1, 2))
            x += bw
        y += hc
    S = np.clip(S, 0, n - 1)
    if streaks:                                               # damp / soot streaks running down
        for _ in range(max(1, w // 40)):
            sx, sy, ln = int(r.integers(0, w)), int(r.integers(0, h // 2)), int(r.integers(h // 6, h // 2))
            wd = int(r.integers(2, 6))
            for yy in range(sy, min(h, sy + ln)):
                fade = (yy - sy) / ln
                for xx in range(sx, min(w, sx + wd)):
                    if r.random() > fade * 0.9 and S[yy, xx] > 1 and (xx + yy) % 2 == 0:
                        S[yy, xx] -= 1
    a = np.zeros((h, w, 4), np.uint8)
    for i, c in enumerate(ramp):
        a[S == i] = c
    if moss is not None:                                      # sparse growth in lower mortar lines
        m = (S == 0) & (np.arange(h)[:, None] > h * 0.6) & (r.random((h, w)) < 0.35)
        a[m] = moss
    return a
