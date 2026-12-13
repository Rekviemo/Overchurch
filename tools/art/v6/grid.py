"""Zoomed view of a pixel image with a coordinate grid. usage: py grid.py in.png out.png [scale] [x0 y0 x1 y1]"""
import sys
from PIL import Image, ImageDraw
im = Image.open(sys.argv[1]).convert('RGBA')
S = int(sys.argv[3]) if len(sys.argv) > 3 else 8
if len(sys.argv) > 7:
    x0, y0, x1, y1 = map(int, sys.argv[4:8]); im = im.crop((x0, y0, x1, y1))
else:
    x0 = y0 = 0
bg = Image.new('RGBA', im.size, (60, 58, 70, 255)); bg.alpha_composite(im)
big = bg.resize((im.width * S, im.height * S), Image.NEAREST)
d = ImageDraw.Draw(big)
for x in range(im.width + 1):
    c = (255, 255, 0, 255) if (x + x0) % 10 == 0 else (40, 40, 48, 255)
    d.line([(x * S, 0), (x * S, big.height)], fill=c)
for y in range(im.height + 1):
    c = (255, 255, 0, 255) if (y + y0) % 10 == 0 else (40, 40, 48, 255)
    d.line([(0, y * S), (big.width, y * S)], fill=c)
for x in range(0, im.width, 10):
    d.text((x * S + 2, 2), str(x + x0 - (x + x0) % 10 if (x + x0) % 10 else x + x0), fill=(255, 255, 0, 255))
for y in range(0, im.height, 10):
    yy = y + y0
    d.text((2, y * S + 2), str(yy), fill=(0, 255, 255, 255))
big.save(sys.argv[2])
