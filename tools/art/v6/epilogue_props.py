"""Small hand-drawn props for the ending films (scripts/cutscenes/epilogue_film.gd).
usage: py epilogue_props.py <assets/sprites>  -> cutscenes/epilogue/{door,bench,candle,stones}.png"""
import os, sys
from PIL import Image, ImageDraw

OL = (22, 16, 18, 255)
W1, W2, W3 = (92, 58, 36, 255), (70, 44, 28, 255), (118, 78, 48, 255)    # door planks
IRON = (52, 50, 56, 255)
STONE, STONE_D = (74, 70, 78, 255), (52, 49, 56, 255)


def arch_mask(w, h, r):
    m = Image.new('L', (w, h)); d = ImageDraw.Draw(m)
    d.rectangle([0, r, w - 1, h - 1], fill=255); d.ellipse([0, 0, w - 1, 2 * r], fill=255)
    return m


def outside(w, h):
    """Dusk over the wasteland, seen through the open door."""
    im = Image.new('RGBA', (w, h)); d = ImageDraw.Draw(im)
    top, mid, low = (58, 52, 88), (214, 120, 74), (250, 196, 120)
    hz = int(h * 0.72)
    for y in range(h):
        if y < hz * 0.55: t = y / (hz * 0.55); c = [int(top[k] + (mid[k] - top[k]) * t) for k in range(3)]
        elif y < hz: t = (y - hz * 0.55) / (hz * 0.45); c = [int(mid[k] + (low[k] - mid[k]) * t) for k in range(3)]
        else: c = [120, 82, 60] if y < hz + 3 else [96, 66, 50]
        d.line([(0, y), (w - 1, y)], fill=tuple(c) + (255,))
    return im


def door(sprites):
    w, h, r = 36, 64, 18
    fw = w + 8
    sheet = Image.new('RGBA', (fw * 3, h + 6))
    m = arch_mask(w, h, r)
    for f in range(3):
        fr = Image.new('RGBA', (fw, h + 6)); d = ImageDraw.Draw(fr)
        # stone surround
        d.ellipse([0, 0, fw - 1, 2 * (r + 4)], fill=STONE); d.rectangle([0, r + 4, fw - 1, h + 5], fill=STONE)
        for y in range(r + 8, h + 4, 7): d.line([(0, y), (3, y)], fill=STONE_D); d.line([(fw - 4, y), (fw - 1, y)], fill=STONE_D)
        hole = Image.new('RGBA', (w, h))
        hole.alpha_composite(outside(w, h) if f else Image.new('RGBA', (w, h), (12, 10, 14, 255)))
        if f:   # the panel swings inward: a narrowing leaf on the hinge side
            leaf = [w, w // 3, 5][f] if f < 3 else 5
            leaf = {1: w // 2, 2: 6}[f]
            pd = ImageDraw.Draw(hole); pd.rectangle([0, 0, leaf - 1, h - 1], fill=W2)
            for x in range(0, leaf, 4): pd.line([(x, 0), (x, h - 1)], fill=W1)
            pd.line([(leaf - 1, 0), (leaf - 1, h - 1)], fill=OL)
        else:
            pd = ImageDraw.Draw(hole)
            for x in range(0, w, 6):
                pd.rectangle([x, 0, x + 5, h - 1], fill=W1 if (x // 6) % 2 else W2); pd.line([(x, 0), (x, h - 1)], fill=(54, 34, 22, 255))
                pd.line([(x + 2, 4), (x + 2, h - 4)], fill=W3)
            for y in (r + 6, h - 14): pd.rectangle([1, y, w - 2, y + 2], fill=IRON)
            pd.rectangle([w - 9, h // 2 + 2, w - 7, h // 2 + 6], fill=(150, 130, 90, 255))   # ring handle
        cut = Image.new('RGBA', (w, h)); cut.paste(hole, (0, 0), m)
        fr.alpha_composite(cut, (4, 4))
        ImageDraw.Draw(fr).arc([3, 3, w + 4, 2 * r + 4], 180, 360, fill=OL)
        sheet.alpha_composite(fr, (f * fw, 0))
    sheet.save(os.path.join(sprites, 'door.png')); print('door', sheet.size)


def rows(img, x0, y0, rr, cols):
    px = img.load()
    for j, r in enumerate(rr):
        for i, ch in enumerate(r):
            if ch in cols: px[x0 + i, y0 + j] = cols[ch]


def bench(sprites):
    im = Image.new('RGBA', (46, 14))
    rows(im, 0, 0, [
        'oooooooooooooooooooooooooooooooooooooooooooooo',
        'oLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLo',
        'oWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWo',
        'oDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDo',
        'oooooooooooooooooooooooooooooooooooooooooooooo',
        '...oWDo..............................oWDo.....',
        '...oWDo..............................oWDo.....',
        '...oWDo..............................oWDo.....',
        '...oWDo..............................oWDo.....',
        '...oWDo..............................oWDo.....',
        '...oWDo..............................oWDo.....',
        '...oWDo..............................oWDo.....',
        '...oWDo..............................oWDo.....',
        '...oooo..............................oooo.....'], {'o': OL, 'L': W3, 'W': W1, 'D': W2})
    im.save(os.path.join(sprites, 'bench.png'))


def candle(sprites):
    """4 frames: a new candle burning down to a stub, on a small iron dish."""
    fw, fh = 9, 22
    sheet = Image.new('RGBA', (fw * 4, fh))
    wax, wax_d = (236, 226, 200, 255), (196, 182, 150, 255)
    for f, hgt in enumerate([12, 9, 6, 3]):
        im = Image.new('RGBA', (fw, fh)); d = ImageDraw.Draw(im)
        d.rectangle([0, fh - 2, fw - 1, fh - 1], fill=IRON); d.line([(0, fh - 2), (fw - 1, fh - 2)], fill=(80, 78, 86, 255))
        top = fh - 2 - hgt
        d.rectangle([2, top, 6, fh - 3], fill=wax); d.line([(6, top), (6, fh - 3)], fill=wax_d); d.line([(2, top), (2, fh - 3)], fill=OL); d.line([(6, top + 1), (6, fh - 3)], fill=OL)
        if f == 1: d.point([(3, top + 2), (3, top + 3)], fill=wax_d)          # a drip
        rows(im, 3, top - 5, ['.y.', 'yWy', 'yWy', '.y.', '.o.'], {'y': (255, 180, 80, 255), 'W': (255, 244, 200, 255), 'o': OL})
        sheet.alpha_composite(im, (f * fw, 0))
    sheet.save(os.path.join(sprites, 'candle.png'))


def stones(sprites):
    shapes = [['..oooo..', '.oLLSSo.', 'oLSSSSDo', 'oSSSSDDo', '.oDDDDo.', '..oooo..'],
              ['.ooo....', 'oLLSo...', 'oSSSDoo.', 'oSSSDDDo', '.ooooooo'],
              ['..oooooo..', '.oLLLSSSo.', 'oLSSSSSSDo', 'oSSSSSSDDo', 'oSSSSSDDDo', '.oDDDDDDo.', '..oooooo..'],
              ['.oo.', 'oLSo', 'oSDo', '.oo.']]
    sheet = Image.new('RGBA', (12 * 4, 8))
    for i, s in enumerate(shapes):
        rows(sheet, i * 12 + 1, 0, s, {'o': OL, 'L': (112, 106, 112, 255), 'S': STONE, 'D': STONE_D})
    sheet.save(os.path.join(sprites, 'stones.png'))


if __name__ == '__main__':
    out = os.path.join(sys.argv[1], 'cutscenes', 'epilogue'); os.makedirs(out, exist_ok=True)
    door(out); bench(out); candle(out); stones(out)
