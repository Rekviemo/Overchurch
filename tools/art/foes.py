"""Enemies at hero scale. acolyte (redrawn), drowned (cisterns), bell_bearer (heavy), candle_wisp (flying).
Humanoids: 64x72, pivot [30,70]. candle_wisp: 32x32, pivot [16,16] (centre: it floats).
Animations: walk (wisp: fly), attack, hurt, death.  usage: python3 foes.py <out_sprites_dir>"""
import os, sys, math
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, hx, outline, glow
import folk
folk.FW = 96   # wide frames so weapons are never clipped (pivot unchanged)
from folk import figure, walk, FH, PX, GY
FW = 96
from mech import write_sheet
import people  # noqa: registers extra ramps

FOES = {
    # faceless temple servant: long grey-blue robe, hood with a blank white mask, swings a censer
    'acolyte': dict(coat=('B0', 'B1', 'B3'), robe=2, head='mask', hoodc=('B1', 'B3'), maskc='W', height=1.0, bulk=6,
                    extras=['wide_sleeves'], hem='Y0', belt='Y0', item='censer', flare=6),
    # drowned pilgrim: soaked rags, hunched, hook pole, pale skin
    'drowned': dict(coat=('B0', 'V1', 'V3'), legs=('B1', 'B2'), robe=1, head='hair', hair=('V1', 'V2'), long_hair=True,
                    skin=('B3', 'B4', 'B5'), stoop=26, height=0.95, bulk=5, extras=['cape'], cape='V1', item='hook', boots=('B1', 'B2')),
    # bell bearer: huge stooped figure carrying a temple bell on its back
    'bell_bearer': dict(coat=('M0', 'M1', 'M3'), legs=('D', 'G'), robe=1, head='mask', hoodc=('M0', 'M2'), maskc='Y2', stoop=22,
                        height=1.15, bulk=9, belt='K', item='bell', gloves='G'),
}

def foe_sheet(name, s, out):
    w = walk(8, 16, 12)
    if name == 'acolyte':  # glides: robe hides the steps, censer swings
        walk_fr = [figure(s, fa=(20, -20), ba=(-6, -8), item_angle=30 * math.sin(i / 8 * math.tau), bob=int(1.5 * abs(math.sin(i / 8 * math.tau))), **{'ff': p['ff'], 'bf': p['bf']}) for i, p in enumerate(w)]
        attack = [figure(s, fa=(a, -10), ba=(-10, -8), item_angle=ia, lean=l) for a, ia, l in ((-30, -60, -4), (60, 40, 6), (110, 100, 12), (40, 20, 4))]
    elif name == 'drowned':
        walk_fr = [figure(s, **dict(p, fa=(30, -40), item_angle=20)) for p in w]
        attack = [figure(s, fa=(f, -30), ba=(-10, -8), item_angle=ia, lean=l) for f, ia, l in ((-20, 80, -6), (40, 40, 4), (90, 0, 14), (60, 15, 8))]
    else:
        walk_fr = [figure(s, **dict(p, fa=(10, -10), ba=(-20, -150))) for p in walk(8, 12, 6)]
        attack = [figure(s, fa=(f, -20), ba=(-20, -150), lean=l, crouch=c) for f, l, c in ((-10, -8, 0), (60, 10, 2), (120, 20, 4), (60, 8, 1))]
    hurt = [figure(s, lean=-8, dx=-2, flash=True, **({'item_angle': 0} if name == 'acolyte' else {})), figure(s, lean=-6, dx=-2)]
    death = [figure(s, lean=10 + k * 10, crouch=k * 4, fade=1 - k * 0.18, fa=(60 - k * 10, -20)) for k in range(5)]
    anims = {'walk': (walk_fr, 9, True), 'attack': (attack, 10, False), 'hurt': (hurt, 10, False), 'death': (death, 8, False)}
    os.makedirs(f'{out}/enemies/{name}', exist_ok=True)
    write_sheet(anims, FW, FH, [PX, GY + 1], f'{out}/enemies/{name}/{name}')
    return walk_fr[0]

def wisp(t, flash=False, burst=0.0):
    im = Image.new('RGBA', (32, 32)); d = ImageDraw.Draw(im)
    cx, cy = 16, 17 + int(2 * math.sin(t))
    # a drop of wax with a candle flame for a head and a little ring of wax tears
    d.ellipse([cx - 5, cy - 2, cx + 5, cy + 9], fill=PAL['W'])
    d.ellipse([cx - 3, cy, cx + 3, cy + 7], fill=PAL['L'])
    for k in range(3):
        a = t + k * math.tau / 3
        d.point((cx + int(9 * math.cos(a)), cy + 4 + int(3 * math.sin(a))), fill=PAL['W'])
    d.line([cx - 4, cy + 9, cx - 5, cy + 12], fill=PAL['L']); d.line([cx + 3, cy + 9, cx + 4, cy + 13], fill=PAL['L'])
    d.point((cx - 2, cy + 3), fill=PAL['K']); d.point((cx + 2, cy + 3), fill=PAL['K'])
    fh = 9 + int(2 * math.sin(t * 2))
    d.polygon([(cx - 3, cy - 1), (cx, cy - fh), (cx + 3, cy - 1)], fill=PAL['O1'])
    d.polygon([(cx - 1, cy - 1), (cx, cy - fh + 3), (cx + 1, cy - 1)], fill=PAL['O3'])
    im = outline(im)
    im = glow(im, cx, cy - 4, 14, PAL['O1'], 0.35)
    if flash:
        a = np.array(im).astype(np.float32); m = a[..., 3] > 0; a[m, :3] = a[m, :3] * 0.3 + 180; im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    if burst:
        a = np.array(im); a[..., 3] = (a[..., 3] * (1 - burst)).astype(np.uint8); im = Image.fromarray(a)
        d = ImageDraw.Draw(im)
        for k in range(8):
            ang = k * math.tau / 8; r = 4 + burst * 12
            d.point((cx + r * math.cos(ang), cy + r * math.sin(ang)), fill=PAL['O2'])
    return im

if __name__ == '__main__':
    out = sys.argv[1]; firsts = []
    for n, s in FOES.items(): firsts.append(foe_sheet(n, s, out))
    os.makedirs(f'{out}/enemies/candle_wisp', exist_ok=True)
    write_sheet({'fly': ([wisp(k * math.tau / 6) for k in range(6)], 8, True),
                 'attack': ([wisp(0), wisp(0.5), wisp(1.0), wisp(1.5)], 10, False),
                 'hurt': ([wisp(0, flash=True), wisp(0)], 10, False),
                 'death': ([wisp(0, burst=k / 5) for k in range(5)], 10, False)}, 32, 32, [16, 16], f'{out}/enemies/candle_wisp/candle_wisp')
    bg = Image.new('RGBA', (FW * 3 + 40, FH), PAL['B2'])
    for i, im in enumerate(firsts): bg.alpha_composite(im, (i * FW, 0))
    bg.alpha_composite(wisp(0), (FW * 3 + 4, 20))
    bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save('/tmp/foes.png')
