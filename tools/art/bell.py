"""Bell tower area + Bell Warden boss (Part I)."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, glow, outline, hx
from masonry import rich_stone
from scene import lancet_mask
from mech import write_sheet
from npc import shade_pass

rng = np.random.default_rng(57)
BLUE = [PAL['B0'], PAL['B1'], PAL['B1'], PAL['B2'], PAL['B2'], PAL['B3']]
WOOD = [PAL['M0'], PAL['M1'], PAL['M2'], PAL['M3'], PAL['M4']]

def gear(r, teeth, t, cols=('G', 'g', 'l', 'D')):
    s = r * 2 + 8
    im = canvas(s, s); d = ImageDraw.Draw(im); c = s / 2
    for k in range(teeth):
        a = (k + t / 4) * 2 * np.pi / teeth
        p = [(c + np.cos(a + e) * rr, c + np.sin(a + e) * rr) for e, rr in ((-0.12, r - 1), (-0.07, r + 3), (0.07, r + 3), (0.12, r - 1))]
        d.polygon(p, fill=PAL[cols[0]])
    d.ellipse([c - r, c - r, c + r, c + r], fill=PAL[cols[0]])
    d.ellipse([c - r + 3, c - r + 3, c + r - 3, c + r - 3], fill=PAL[cols[1]])
    for k in range(4):  # spokes holes
        a = (k + t / 4) * np.pi / 2 + np.pi / 4
        hx_, hy = c + np.cos(a) * r * 0.55, c + np.sin(a) * r * 0.55
        d.ellipse([hx_ - r * 0.2, hy - r * 0.2, hx_ + r * 0.2, hy + r * 0.2], fill=(0, 0, 0, 0))
    d.ellipse([c - 4, c - 4, c + 4, c + 4], fill=PAL[cols[3]]); d.ellipse([c - 2, c - 2, c + 2, c + 2], fill=PAL[cols[2]])
    d.arc([c - r + 1, c - r + 1, c + r - 1, c + r - 1], 180, 270, fill=PAL[cols[2]])
    return outline(im)

def great_bell(swing=0):
    im = canvas(140, 130); d = ImageDraw.Draw(im)
    cx = 70
    d.rectangle([cx - 10, 0, cx + 10, 10], fill=PAL['Y0'])  # crown/yoke
    d.rectangle([0, 4, 139, 9], fill=PAL['M1']); d.line([0, 4, 139, 4], fill=PAL['M3'])
    pts = [(cx - 24, 12), (cx + 24, 12), (cx + 32, 40), (cx + 38, 80), (cx + 56, 112), (cx - 56, 112), (cx - 38, 80), (cx - 32, 40)]
    d.polygon(pts, fill=PAL['Y1'])
    d.polygon([(cx - 58, 112), (cx + 58, 112), (cx + 60, 120), (cx - 60, 120)], fill=PAL['Y0'])
    for y in (28, 34, 96, 102): d.line([cx - 30 - (y - 20) // 3, y, cx + 30 + (y - 20) // 3, y], fill=PAL['Y0'])
    # light / shade bands
    d.polygon([(cx - 22, 14), (cx - 14, 14), (cx - 24, 110), (cx - 44, 110)], fill=PAL['Y2'])
    d.polygon([(cx - 18, 16), (cx - 15, 16), (cx - 28, 108), (cx - 32, 108)], fill=PAL['Y3'])
    d.polygon([(cx + 18, 14), (cx + 24, 14), (cx + 54, 110), (cx + 36, 110)], fill=PAL['Y0'])
    for k, cy in enumerate((60, 68, 76)):  # three rings relief
        d.ellipse([cx - 7, cy - 4, cx + 7, cy + 4], outline=PAL['Y3'])
    # crack (it has no tongue: GDD paradox scripture)
    d.line([cx + 10, 40, cx + 14, 60, cx + 8, 74, cx + 16, 96], fill=PAL['D'])
    a = np.array(im)
    return outline(Image.fromarray(a))

def warden_frame(pose='idle', t=0, flash=False, collapse=0.0):
    """96x96 boss: tall hunched servant grown into the mechanism, ropes/chains rising from its back,
    a bell-mouthed hood hiding the face, a long hammer."""
    W, H = 128, 112
    im = canvas(W, H); d = ImageDraw.Draw(im)
    g = 110                          # ground
    sway = [0, 1, 1, 0][t % 4] if pose == 'idle' else 0
    sink = int(collapse * 40)
    bx = 56 + sway
    top = 36 + sink
    # chains / ropes to the ceiling (slack when collapsing)
    for k, (x0, x1) in enumerate(((bx - 6, bx - 14), (bx + 2, bx + 6), (bx + 10, bx + 22))):
        if collapse < 0.5:
            d.line([x0, top + 10, x1, 0], fill=PAL['g']);
            for y in range(0, top + 10, 4): d.point((x0 + (x1 - x0) * (1 - y / (top + 10)), y), fill=PAL['L'])
        else:
            d.line([x0, top + 10, x0 - 6 + k * 6, g], fill=PAL['g'])
    # robe body (hunched trapezoid)
    robe = [(bx + 4, top + 12), (bx - 8, top + 6), (bx - 18, top + 12), (bx - 24, top + 30), (bx - 26, g),
            (bx + 24, g - sink // 4), (bx + 20, top + 40), (bx + 16, top + 18)]
    d.polygon(robe, fill=PAL['g'])
    d.polygon([(bx - 8, top + 6), (bx - 18, top + 12), (bx - 24, top + 30), (bx - 26, g), (bx - 20, g), (bx - 16, top + 30), (bx - 10, top + 14)], fill=PAL['l'])
    d.line([(bx - 8, top + 6), (bx - 18, top + 12), (bx - 24, top + 30)], fill=PAL['L'])
    d.polygon([(bx + 16, top + 18), (bx + 20, top + 40), (bx + 24, g), (bx + 16, g), (bx + 14, top + 40)], fill=PAL['G'])
    for fx in (bx - 10, bx - 2, bx + 6, bx + 12): d.line([fx, top + 34, fx + (fx - bx) // 4, g], fill=PAL['G'])
    for x in range(bx - 24, bx + 24, 6):   # tattered hem
        d.polygon([(x, g + 1), (x + 3, g - 4), (x + 6, g + 1)], fill=(0, 0, 0, 0))
    d.line([bx - 18, top + 28, bx + 18, top + 32], fill=PAL['M1'], width=2)   # rope girdle
    d.line([bx - 2, top + 30, bx - 4, top + 44], fill=PAL['M1'])
    # iron collar & mechanism plates grown into the back
    d.rectangle([bx - 12, top + 10, bx + 12, top + 16], fill=PAL['D']); d.line([bx - 12, top + 10, bx + 12, top + 10], fill=PAL['l'])
    for y in range(top + 20, top + 50, 8):
        d.rectangle([bx - 20, y, bx - 14, y + 5], fill=PAL['D']); d.point((bx - 17, y + 2), fill=PAL['Y1'])
    # hood shaped like a bell, face is a dark mouth with one dim light
    hx_ = bx + 6 + (3 if pose == 'strike' and t in (2, 3) else 0)
    d.polygon([(hx_ - 10, top + 14), (hx_ - 7, top - 2), (hx_, top - 8), (hx_ + 7, top - 2), (hx_ + 12, top + 14)], fill=PAL['Y1'])
    d.line([hx_ - 7, top - 2, hx_ - 10, top + 14], fill=PAL['Y2'])
    d.ellipse([hx_ - 6, top + 6, hx_ + 8, top + 16], fill=PAL['K'])
    d.point((hx_ + 3, top + 10), fill=PAL['O2'] if not collapse else PAL['D'])
    d.line([hx_ - 10, top + 14, hx_ + 12, top + 14], fill=PAL['Y0'])
    # arms + hammer
    if pose == 'strike':
        ang = [120, 150, 20, -40, -40, 60][t]      # wind up -> high -> slam -> rest
    elif pose == 'death':
        ang = -80
    else:
        ang = -60 + sway * 4
    a = np.radians(ang)
    sh = (bx + 10, top + 20)
    hand = (sh[0] + np.cos(a) * 14, sh[1] - np.sin(a) * 14)
    d.line([sh, hand], fill=PAL['G'], width=5); d.line([sh, hand], fill=PAL['g'], width=2)
    head = (hand[0] + np.cos(a) * 30, hand[1] - np.sin(a) * 30)
    d.line([hand, head], fill=PAL['M2'], width=3)
    perp = (np.sin(a) * 11, np.cos(a) * 11)
    hp = [(head[0] - perp[0] - np.cos(a) * 2, head[1] - perp[1] + np.sin(a) * 2), (head[0] + perp[0] - np.cos(a) * 2, head[1] + perp[1] + np.sin(a) * 2),
          (head[0] + perp[0] + np.cos(a) * 12, head[1] + perp[1] - np.sin(a) * 12), (head[0] - perp[0] + np.cos(a) * 12, head[1] - perp[1] - np.sin(a) * 12)]
    d.polygon(hp, fill=PAL['g']); d.line(hp[0:2], fill=PAL['L']); d.line(hp[2:4], fill=PAL['D'])
    d.line([(hp[0][0] + hp[3][0]) / 2, (hp[0][1] + hp[3][1]) / 2, (hp[1][0] + hp[2][0]) / 2, (hp[1][1] + hp[2][1]) / 2], fill=PAL['Y1'])
    d.ellipse([hand[0] - 3, hand[1] - 3, hand[0] + 3, hand[1] + 3], fill=PAL['S1'])
    if pose == 'strike' and t == 3:  # ground shockwave
        for k, c in enumerate(('W', 'B5', 'B4')):
            d.arc([head[0] - 18 - k * 6, g - 8 - k * 2, head[0] + 18 + k * 6, g + 8 + k * 2], 180, 360, fill=PAL[c], width=1)
    im = outline(Image.fromarray(shade_pass(np.array(im))))
    if flash or collapse:
        f = np.array(im).astype(np.float32); m = f[..., 3] > 0
        if flash: f[m, :3] = f[m, :3] * 0.3 + np.array([214, 207, 194]) * 0.7
        if collapse > 0.6:
            holes = np.random.default_rng(int(collapse * 10)).random(m.shape) < (collapse - 0.6) * 2
            f[m & holes, 3] = 0
        im = Image.fromarray(np.clip(f, 0, 255).astype(np.uint8))
    return im

def backgrounds(W, H):
    """Tall tower shaft, 640x1080 (three screens high) so the climb can scroll vertically."""
    yy, xx = np.mgrid[0:H, 0:W]
    far = rich_stone(W, H, BLUE, seed=61, course=(9, 13), block=(16, 34), moss=hx('2a3330'))
    f = far.astype(np.float32); f[..., :3] *= (0.55 + 0.45 * (yy / H))[..., None]; far = np.clip(f, 0, 255).astype(np.uint8)
    img = Image.fromarray(far); d = ImageDraw.Draw(img)
    # narrow slit windows with cold light
    for y in range(80, H, 260):
        for x in (110, 520):
            a = np.array(img); m = lancet_mask(H, W, x - 7, x + 7, y + 10, y + 70); a[m] = PAL['B4']
            img = Image.fromarray(a); d = ImageDraw.Draw(img)
            d.line([x, y - 2, x, y + 70], fill=PAL['B2'])
            sh = canvas(W, H); sd = ImageDraw.Draw(sh)
            sd.polygon([(x - 7, y + 20), (x + 7, y + 20), (x + 80 if x < 300 else x - 20, y + 220), (x + 40 if x < 300 else x - 80, y + 220)], fill=PAL['B5'][:3] + (22,))
            img.alpha_composite(sh); d = ImageDraw.Draw(img)
    far = img
    mid = canvas(W, H); d = ImageDraw.Draw(mid)
    # timber scaffolding, ropes, gears in the walls
    for y in range(140, H, 180):
        d.rectangle([0, y, W, y + 5], fill=PAL['M1']); d.line([0, y, W, y], fill=PAL['M3'])
        for x in range(30, W, 120): d.line([x, y + 5, x + 40, y + 60], fill=PAL['M1'], width=3)
    for x in (200, 430):
        d.line([x, 0, x, H], fill=PAL['M2'], width=2)
        for y in range(0, H, 6): d.point((x + (y // 6) % 2, y), fill=PAL['M4'])
    for (cx, cy, r) in ((60, 300, 40), (600, 520, 52), (80, 820, 34), (560, 960, 30)):
        mid.alpha_composite(gear(r, 12, 0, ('D', 'G', 'g', 'K')), (cx - r - 4, cy - r - 4))
    return far, mid

def build(out):
    pd, bd = f'{out}/props/bell_tower', f'{out}/backgrounds/bell_tower'
    for p in (pd, bd): os.makedirs(p, exist_ok=True)
    far, mid = backgrounds(640, 1080)
    far.save(f'{bd}/far.png'); mid.save(f'{bd}/mid.png')
    write_sheet({'spin': ([gear(14, 10, t) for t in range(4)], 8, True)}, 36, 36, [18, 18], f'{pd}/gear_small')
    write_sheet({'spin': ([gear(30, 14, t) for t in range(4)], 6, True)}, 68, 68, [34, 34], f'{pd}/gear_big')
    great_bell().save(f'{pd}/great_bell.png')
    anims = {'idle': ([warden_frame('idle', t) for t in range(4)], 4, True),
             'strike': ([warden_frame('strike', t) for t in range(6)], 10, False),
             'hurt': ([warden_frame('idle', 0, flash=True), warden_frame('idle', 1)], 10, False),
             'death': ([warden_frame('death', 0, collapse=c) for c in (0.1, 0.3, 0.5, 0.7, 0.85, 0.95)], 6, False)}
    write_sheet(anims, 128, 112, [56, 110], f'{out}/enemies/bell_warden/bell_warden')
    # portrait
    from npc2 import auto_portrait
    fr = warden_frame('idle', 0).crop((44, 22, 74, 52)).resize((60, 60), Image.NEAREST)
    pt = canvas(64, 64); d = ImageDraw.Draw(pt)
    d.rectangle([0, 0, 63, 63], fill=PAL['K']); d.rectangle([2, 2, 61, 61], fill=PAL['B1'])
    pt.alpha_composite(fr, (2, 2)); d = ImageDraw.Draw(pt)
    d.rectangle([0, 0, 63, 63], outline=PAL['Y1']); d.rectangle([1, 1, 62, 62], outline=PAL['Y0'])
    pt.save(f'{out}/ui/portrait_bell_warden.png')
    # demo (top screen of the tower with the bell)
    sc = far.crop((0, 0, 640, 360)).convert('RGBA'); sc.alpha_composite(mid.crop((0, 0, 640, 360)))
    sc.alpha_composite(great_bell(), (250, 10))
    sc = glow(sc, 320, 90, 120, PAL['Y2'], 0.18)
    from temple import tileset
    tl = tileset()
    for x in range(0, 640, 16):
        sc.alpha_composite(Image.fromarray(tl['ledge_wood']), (x, 288)) if 120 <= x < 520 else None
    sc.alpha_composite(warden_frame('strike', 1), (314, 288 - 110))
    from hero48 import frame as hf
    sc.alpha_composite(hf(staff=(10, 2, -2), lean=1), (150, 288 - 54))
    return sc

if __name__ == '__main__':
    out = sys.argv[1]
    build(out).save(f'{out}/../bell_tower_demo.png')
