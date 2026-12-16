"""Постаревший путник для концовки «Хранитель».

Берёт лист Старого служителя (assets/sprites/npc/keeper) и делает из него путника
через много лет: ряса перекрашена в почти чёрный плащ путника, на плечах — его
бордовый шарф (кольцо: Смотритель когда-то тоже был путником).

python3 tools/art/traveler_old.py  ->  assets/sprites/npc/traveler_old/traveler_old.{png,json}
"""
import json
import os
import shutil

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "assets/sprites/npc/keeper/keeper")
DST_DIR = os.path.join(ROOT, "assets/sprites/npc/traveler_old")
DST = os.path.join(DST_DIR, "traveler_old")

# Плащ путника (hero_rig: H0..H4), бордовый шарф.
CLOAK = [(17, 15, 21), (24, 21, 23), (30, 28, 29), (35, 33, 35), (42, 39, 38), (46, 45, 47)]
SCARF = (97, 33, 47)
SCARF_HI = (128, 46, 60)
SCARF_LO = (66, 22, 34)
OUT = (12, 10, 14)


def is_robe(c):
    r, g, b = c[:3]
    # синевато-серые тона рясы: синий канал заметно выше красного
    return b - r >= 12 and b < 110 and r < 80


def robe_to_cloak(c):
    r, g, b, a = c
    lum = (r + g + b) / 3.0                      # 40..70 у рясы
    k = max(0.0, min(1.0, (lum - 38.0) / 34.0))
    i = int(round(k * (len(CLOAK) - 1)))
    return CLOAK[i] + (a,)


def is_beard(c):
    r, g, b = c[:3]
    return r > 225 and g > 225 and b > 210


def frame_scarf(fr):
    """Шарф: обмотка по плечам под бородой и хвост, свисающий за спиной."""
    w, h = fr.size
    px = fr.load()
    beard = [(x, y) for y in range(h) for x in range(w) if px[x, y][3] and is_beard(px[x, y])]
    if not beard:
        return
    by = max(y for _, y in beard)               # низ бороды
    bx0 = min(x for x, y in beard if y >= by - 3)
    bx1 = max(x for x, y in beard if y >= by - 3)
    # обмотка: 3 ряда сразу под бородой, по всей ширине тела в этих рядах
    for dy in range(3):
        y = by - 1 + dy
        xs = [x for x in range(w) if px[x, y][3] and not is_beard(px[x, y])
              and (is_robe_cloak(px[x, y]))]
        if not xs:
            continue
        x0, x1 = min(xs), max(xs)
        for x in range(x0, min(x1, bx1 + 1) + 1):
            if not px[x, y][3] or is_beard(px[x, y]):
                continue
            col = SCARF_HI if dy == 0 else (SCARF if dy == 1 else SCARF_LO)
            px[x, y] = col + (255,)
    # хвост за спиной: от левого края обмотки вниз, слегка отлетает назад
    xs = [x for x in range(w) if px[x, by][3]]
    if not xs:
        return
    back = min(xs)
    for i in range(10):
        y = by + 2 + i
        x = back + 1 - (i // 4)
        for dx in (0, 1):
            if 0 <= x + dx < w and y < h:
                px[x + dx, y] = (SCARF if dx else SCARF_LO) + (255,)
        if 0 <= x - 1 < w and y < h and not px[x - 1, y][3]:
            px[x - 1, y] = OUT + (255,)
    # кисточка
    y = by + 12
    x = back + 1 - 2
    for dx in (0, 1):
        if 0 <= x + dx < w and y < h:
            px[x + dx, y] = SCARF_HI + (255,)


def is_robe_cloak(c):
    return tuple(c[:3]) in CLOAK or is_robe(c)


def main():
    meta = json.load(open(SRC + ".json"))
    img = Image.open(SRC + ".png").convert("RGBA")
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            c = px[x, y]
            if c[3] and is_robe(c):
                px[x, y] = robe_to_cloak(c)
    fw, fh = meta["frame_w"], meta["frame_h"]
    for row in range(img.height // fh):
        for col in range(img.width // fw):
            box = (col * fw, row * fh, (col + 1) * fw, (row + 1) * fh)
            fr = img.crop(box)
            if fr.getbbox() is None:
                continue
            frame_scarf(fr)
            img.paste(fr, box)
    os.makedirs(DST_DIR, exist_ok=True)
    img.save(DST + ".png")
    meta["note"] = "Путник через много лет (концовка «Хранитель»). Генератор: tools/art/traveler_old.py"
    with open(DST + ".json", "w") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print("ok", DST + ".png", img.size)
    portrait()


def portrait():
    """Портрет для окна диалога: портрет служителя, плащ путника и шарф под бородой."""
    src = os.path.join(ROOT, "assets/sprites/ui/portrait_keeper.png")
    dst = os.path.join(ROOT, "assets/sprites/ui/portrait_traveler_old.png")
    im = Image.open(src).convert("RGBA")
    px = im.load()
    w, h = im.size
    # тело — слева от бороды; правее бороды — фон, его не трогаем
    def body_limit(y):
        xs = [x for x in range(w) if is_beard(px[x, y])]
        return min(xs) if xs else int(w * 0.5)
    for y in range(h // 2, h - 2):
        lim = body_limit(y)
        for x in range(2, lim):
            c = px[x, y]
            if c[3] and is_robe(c) and not is_bg(c):
                px[x, y] = robe_to_cloak(c)
    # шарф: обмотка у самой бороды и полоса через плечо
    for y in range(h // 2, h - 2):
        lim = body_limit(y)
        for x in range(2, lim):
            c = px[x, y]
            if tuple(c[:3]) not in CLOAK:
                continue
            near = lim - x <= 3 and y >= h - 22
            band = h - 15 <= y <= h - 10
            if near or band:
                k = y - (h - 15)
                col = SCARF if near else (SCARF_HI if k <= 1 else (SCARF if k <= 3 else SCARF_LO))
                px[x, y] = col + (255,)
    im.save(dst)
    print("ok", dst)


def is_bg(c):
    r, g, b = c[:3]
    return r < 30 and g < 35 and b < 50 and b - r > 15


if __name__ == "__main__":
    main()
