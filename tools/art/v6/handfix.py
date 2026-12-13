"""Hand-finish pass for the bell warden (Gemini, Recraft style).
Erases the AI's mismatched bell-hammers and draws one hammer by hand in every pose, fixes the ember glow,
then builds animations with hand-made in-between frames (anticipation, mid-swing with smear, recoil).
usage (from a work folder):
  py <repo>/tools/art/v6/pxboss.py <repo>/art_src/concepts/warden_v6_sheet.png out/gemrc 150
  py <repo>/tools/art/v6/handfix.py <repo>/assets/sprites <repo>/art_src/concepts/warden_v6_sheet.png
reads out/gemrc_pose*.png, writes out/hf_* previews, the game sheet bell_warden.png/json and the dialogue portrait."""
import math, os, sys, json
import numpy as np
from PIL import Image, ImageDraw

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, REPO + '/v5'); sys.path.append(REPO + '/v4')
from paint import flash, dissolve, glow       # noqa
from build5 import impact                      # noqa

OL = (25, 20, 23, 255)          # outline
BR = [(67, 48, 42), (95, 78, 69), (134, 108, 89), (173, 131, 106), (214, 176, 140)]   # bronze ramp, dark -> highlight
IR = [(46, 40, 41), (69, 72, 77), (107, 107, 105)]                                    # iron bands
WD = [(56, 40, 34), (81, 63, 56), (114, 91, 78)]                                      # wooden haft
EMB = [(255, 222, 150), (255, 150, 60), (214, 96, 34)]

P = [Image.open(f'out/gemrc_pose{i}.png').convert('RGBA') for i in range(3)]
meta = json.load(open('out/gemrc_meta.json'))
O = 16   # working margin so the hammer may reach past the AI pose's box


def padded(im):
    b = Image.new('RGBA', (im.width + 2 * O, im.height + 2 * O), (0, 0, 0, 0)); b.paste(im, (O, O)); return b


P = [padded(p) for p in P]
for m in meta: m['anchor'] = [m['anchor'][0] + O, m['anchor'][1] + O]


def erase(im, boxes):
    a = np.array(im)
    for x0, y0, x1, y1 in boxes: a[y0 + O:y1 + O, x0 + O:x1 + O, 3] = 0
    return Image.fromarray(a)


def put(a, x, y, c):
    x, y = int(round(x)), int(round(y))
    if 0 <= y < a.shape[0] and 0 <= x < a.shape[1]:
        a[y, x] = (*c[:3], 255)


def hammer(im, grip, ang, haft=22, back=6, L=22, W=12, pad=16):
    """Draw the warden's hammer. grip: where the hands hold it; ang: direction from grip to the head (radians).
    The head is a bronze block L px across the haft and W px along it, with two iron bands and a striking face.
    Light comes from the top-left; every pixel is shaded from its position inside the head."""
    a = np.array(im)
    pw, ph = im.width + 2 * pad, im.height + 2 * pad
    big = np.zeros((ph, pw, 4), np.uint8); big[pad:pad + im.height, pad:pad + im.width] = a
    gx, gy = grip[0] + pad, grip[1] + pad
    dx, dy = math.cos(ang), math.sin(ang)
    nx, ny = -dy, dx                     # across the haft
    # haft: 2 px wide, outlined, from behind the hands to the head
    hx0, hy0 = gx - dx * back, gy - dy * back
    hx1, hy1 = gx + dx * haft, gy + dy * haft
    n = int(math.hypot(hx1 - hx0, hy1 - hy0) * 2)
    lit = 1 if (nx * -1 + ny * -1) > 0 else -1      # which side of the haft faces the light
    for k in range(n + 1):
        t = k / n; x, y = hx0 + (hx1 - hx0) * t, hy0 + (hy1 - hy0) * t
        for s in (-1.5, 1.5): put(big, x + nx * s, y + ny * s, OL)
    for k in range(n + 1):
        t = k / n; x, y = hx0 + (hx1 - hx0) * t, hy0 + (hy1 - hy0) * t
        put(big, x + nx * 0.5 * lit, y + ny * 0.5 * lit, WD[2]); put(big, x - nx * 0.5 * lit, y - ny * 0.5 * lit, WD[1])
    # pommel cap at the back end
    for s in (-1, 0, 1): put(big, hx0 + nx * s - dx, hy0 + ny * s - dy, IR[1])
    # head: rasterize the rotated block
    cx, cy = hx1 + dx * (W / 2 - 1), hy1 + dy * (W / 2 - 1)
    r = int(max(L, W)) + 2
    inside = {}
    for y in range(int(cy) - r, int(cy) + r + 1):
        for x in range(int(cx) - r, int(cx) + r + 1):
            u = (x - cx) * nx + (y - cy) * ny            # across, -L/2..L/2
            v = (x - cx) * dx + (y - cy) * dy            # along haft, -W/2..W/2
            if abs(u) <= L / 2 and abs(v) <= W / 2:
                inside[(x, y)] = (u, v)
    for (x, y), (u, v) in inside.items():
        # light from top-left in screen space: brighter where the surface normal points up-left
        nxs = (x - cx); nys = (y - cy)
        l = -(nxs * 0.6 + nys * 0.8) / max(L, W) * 2.2         # -1..1 roughly
        tone = 2 + (1 if l > 0.35 else 0) + (-1 if l < -0.25 else 0) + (-1 if l < -0.75 else 0)
        c = BR[max(0, min(4, tone))]
        if abs(abs(u) - L / 2 + 2.2) < 0.9: c = IR[2] if l > 0 else IR[1]   # iron bands near both faces
        if abs(u) > L / 2 - 1.0: c = BR[1] if l < 0 else BR[2]              # striking faces
        if abs(v) < 0.8 and abs(u) < 2: c = IR[0]                            # haft socket
        put(big, x, y, c)
    # one highlight glint on the lit top edge
    hl = min(inside, key=lambda p: (p[0] - cx) * 0.6 + (p[1] - cy) * 0.8)
    put(big, hl[0] + 1, hl[1] + 1, BR[4]); put(big, hl[0] + 2, hl[1] + 1, BR[4])
    # outline the head
    keys = set(inside)
    for (x, y) in list(keys):
        for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + ox, y + oy)
            if q not in keys and big[q[1], q[0], 3] == 0 or (q not in keys and tuple(big[q[1], q[0], :3]) in [WD[1], WD[2]]):
                put(big, q[0], q[1], OL)
    # the fist closed over the haft, drawn pixel by pixel (o outline, S lit skin, s shaded skin)
    FIST = ['.oo.', 'oSSo', 'oSso', '.oo.']
    for fy, row in enumerate(FIST):
        for fx, ch in enumerate(row):
            if ch != '.': put(big, gx - 2 + fx, gy - 2 + fy, {'o': OL, 'S': (167, 183, 187), 's': (117, 129, 133)}[ch])
    return Image.fromarray(big[pad:pad + im.height, pad:pad + im.width]), (hx1 + dx * W - pad, hy1 + dy * W - pad)


def ember(im, x, y, k=1.0):
    if k <= 0: return im
    im = glow(im, x, y, 7, (255, 150, 60), 0.55 * k)
    d = ImageDraw.Draw(im)
    d.point((x, y), fill=(*EMB[0], 255)); d.point((x + 1, y), fill=(*EMB[1], 255)); d.point((x - 1, y), fill=(*EMB[2], 255))
    return im


# --- 1. erase the AI's hammers (heads and the part of the haft beyond the hands)
P[0] = erase(P[0], [(53, 86, 74, 118)])
P[1] = erase(P[1], [(0, 22, 36, 52), (36, 24, 40, 32)])
P[2] = erase(P[2], [(86, 112, 109, 150), (80, 116, 86, 136), (77, 112, 80, 118)])

# --- 1b. chains: erase the AI's blurry chains and draw clean links by hand (3 px face-on link, 2 px edge-on link)
RU = [(58, 38, 34), (95, 64, 48), (140, 96, 66)]   # rust: dark, mid, lit
LINK = ['.m.', 'm.l', 'm.l', 'm.l', '.m.', '.d.', '.d.']
CHAINS = [[(27, 0, 19), (44, 0, 19)], [(43, 0, 18)], [(62, 0, 47), (79, 0, 47)]]   # (x, top, bottom) in pose px


def chains(im, spec):
    a = np.array(im)
    for cx, y0, y1 in spec:
        a[y0 + O:y1 + O, cx - 3 + O:cx + 4 + O, 3] = 0
        for y in range(y0, y1):
            row = LINK[(y - y0) % len(LINK)]
            for k, ch in enumerate(row):
                x = cx - 1 + k
                if ch == '.': continue
                put(a, x + O, y + O, {'m': RU[1], 'l': RU[2], 'd': RU[0]}[ch])
        # dark outline around the links
        for y in range(y0, y1):
            for x in range(cx - 3, cx + 4):
                if a[y + O, x + O, 3] == 0 and any(a[y + O + dy, x + O + dx, 3] and tuple(a[y + O + dy, x + O + dx, :3]) in RU
                                                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    if not (abs(x - cx) <= 1 and LINK[(y - y0) % len(LINK)][x - cx + 1] == '.'):
                        put(a, x + O, y + O, OL)
    return Image.fromarray(a)


for i in range(3): P[i] = chains(P[i], CHAINS[i])

# hand positions (where the fists are) and hammer angles, read off the grid views
GRIP = [(50 + O, 90 + O), (44 + O, 27 + O), (74 + O, 111 + O)]
ANG = [math.radians(62), math.radians(200), math.radians(66)]
EYE = [(45 + O, 47 + O), (59 + O, 55 + O), (77 + O, 70 + O)]

clean = [p.copy() for p in P]           # bodies without hammer, for in-betweens
FIN, HEAD = [], []
for i in range(3):
    im, head = hammer(P[i], GRIP[i], ANG[i], haft=[15, 22, 25][i])
    FIN.append(im); HEAD.append(head)

os.makedirs('out', exist_ok=True)
for i, im in enumerate(FIN): im.save(f'out/hf_pose{i}.png')

# --- 2. frames
FW, FH = 176, 160
PV = [72, 154]
anchors = [m['anchor'] for m in meta]


def frame(i, body=None, dx=0, dy=0, eye=1.0, ham=None):
    """ham: (grip, angle, haft) to draw a hammer on a clean body (for in-betweens)."""
    src = body if body is not None else FIN[i]
    if ham is not None:
        src, _ = hammer(clean[i], *ham)
    f = Image.new('RGBA', (FW, FH), (0, 0, 0, 0))
    x, y = int(round(PV[0] - anchors[i][0] + dx)), int(round(PV[1] - anchors[i][1] + dy))
    f.paste(src, (x, y), src)
    f = ember(f, x + EYE[i][0], y + EYE[i][1], eye)
    return f, (x, y)


def smear(f, cx, cy, r, a0, a1, col=(214, 176, 140)):
    d = ImageDraw.Draw(f)
    for j, al in enumerate((200, 130, 70)):
        rr = r - j * 2
        d.arc([cx - rr, cy - rr, cx + rr, cy + rr], a0, a1, fill=(*col, al), width=1)
    return f


def bob(i, dy, eye):
    f, _ = frame(i, dy=dy, eye=eye)
    return f


# idle: the chains hold him, he sways a pixel and the ember breathes
idle = [bob(0, 0, 1.0), bob(0, 1, 0.8), bob(0, 2, 0.6), bob(0, 1, 0.85)]

# strike: idle -> lift (hand-drawn anticipation: hammer swung back behind the bell) -> raised -> mid-swing (smear)
#         -> impact -> recoil -> settle
lift, _ = frame(1, ham=((44 + O, 27 + O), math.radians(165), 18), dy=1)
raised, _ = frame(1, dy=-2)
mid, (mx, my) = frame(2, ham=((74 + O, 111 + O), math.radians(-10), 22), dy=-4)
mid = smear(mid, mx + 74 + O, my + 111 + O, 22, 200, 350)
hit, (hx, hy) = frame(2)
ix, iy = hx + HEAD[2][0] - 4, hy + 149 + O
hit1 = impact(hit.copy(), ix, iy)
hit2 = impact(frame(2, dy=1)[0], ix, iy, 1)
recoil, _ = frame(2, ham=((74 + O, 111 + O), math.radians(45), 24), dy=-1)
strike = [lift, raised, mid, hit1, hit2, recoil, bob(0, 1, 0.9)]

hurt = [flash(frame(0, dx=-3)[0]), frame(0, dx=-2, eye=0.3)[0]]
death = [hit, frame(2, dy=2, eye=.5)[0], dissolve(frame(2, dy=3, eye=.2)[0], 0.15, 1),
         dissolve(frame(2, dy=4, eye=0)[0], 0.35, 2), dissolve(frame(2, dy=5, eye=0)[0], 0.6, 3),
         dissolve(frame(2, dy=6, eye=0)[0], 0.85, 4)]
anims = {'idle': (idle, 4), 'strike': (strike, 10), 'hurt': (hurt, 8), 'death': (death, 6)}

BG = (26, 24, 32, 255); S = 3
sheet = Image.new('RGBA', (FW * 8, FH * 4), (0, 0, 0, 0))
for r, (n, (frames, fps)) in enumerate(anims.items()):
    for c, f in enumerate(frames): sheet.paste(f, (c * FW, r * FH))
    gf = []
    for f in frames:
        b = Image.new('RGBA', (FW, FH), BG); b.alpha_composite(f)
        gf.append(b.convert('RGB').resize((FW * S, FH * S), Image.NEAREST))
    hold = [int(1000 / fps)] * len(gf)
    if n == 'strike': hold[1] = 260; hold[3] = 180
    if n != 'idle': hold[-1] += 400
    gf[0].save(f'out/hf_{n}.gif', save_all=True, append_images=gf[1:], duration=hold, loop=0, disposal=1)
sheet.save('out/hf_sheet.png')
# poses strip x3
FIN = [p.crop(p.getbbox()) for p in FIN]
strip = Image.new('RGBA', (sum(p.width + 8 for p in FIN), 152), (0, 0, 0, 0)); x = 0
for p in FIN: strip.paste(p, (x, 152 - p.height), p); x += p.width + 8
b = Image.new('RGBA', strip.size, BG); b.alpha_composite(strip)
b.resize((strip.width * S, strip.height * S), Image.NEAREST).save('out/hf_poses_x3.png')
# strike frames strip x3 (to show the hand-drawn in-betweens)
st = Image.new('RGBA', (FW * len(strike), FH), BG)
for c, f in enumerate(strike): st.alpha_composite(f, (c * FW, 0))
st.resize((st.width * 2, st.height * 2), Image.NEAREST).save('out/hf_strike_frames.png')
print('ok', HEAD)

# --- 3. game sheet in the format SpriteFramesLoader reads, and chain x for bell_warden.gd
from build5 import write_sheet
GAME = sys.argv[1] if len(sys.argv) > 1 else None
if GAME:
    write_sheet({'idle': (idle, 4, True), 'strike': (strike, 10, False), 'hurt': (hurt, 10, False), 'death': (death, 6, False)},
                FW, FH, PV, GAME + '/enemies/bell_warden/bell_warden')
    x0 = PV[0] - anchors[0][0]
    print('CHAIN_X', [round(x0 + cx + O - PV[0]) for cx, _, _ in CHAINS[0]])

    if len(sys.argv) > 2:   # dialogue portrait 64x64: bust of the first pose, same backdrop as the other bosses
        from px import key, palette_from, pixelize2, outline
        from build5 import clean
        ui = GAME + '/ui/portrait_bell_warden.png'
        old = Image.open(ui).convert('RGBA')
        from px import calm
        src = key(Image.open(sys.argv[2]).convert('RGB'))
        a_ = np.array(src); a_[a_[..., :3].min(axis=2) > 232, 3] = 0           # white holes in the chain links
        src = calm(Image.fromarray(a_).crop((160, 90, 380, 310)), 7)
        sc = 60 / src.width
        pal = palette_from([src], sc, 14)
        bust = clean(outline(pixelize2(src, sc, pal, ss=4), k=0.2), 4)
        inner = Image.new('RGBA', (60, 60), (22, 33, 50, 255))
        g = ImageDraw.Draw(inner)
        for yy in range(60):
            c = int(14 + yy * 0.25); g.line([(0, yy), (59, yy)], fill=(c, c + 9, c + 22, 255))
        inner.alpha_composite(bust, (0, 60 - bust.height))
        inner = ember(inner, 43, 41, 0.8)
        old.paste(inner, (2, 2)); old.save(ui)
