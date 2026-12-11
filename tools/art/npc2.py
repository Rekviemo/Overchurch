"""Part I characters: abbot Sabin, Vedran, Gash, court guard, villagers. 32x48 frames like keeper."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, outline, hx
from npc import grid, shade_pass
from mech import write_sheet
from part1_areas import  T  # noqa (keeps tools together)

# extra ramps
PAL.update({'V0': hx('1b211e'), 'V1': hx('29322c'), 'V2': hx('3b463c'), 'V3': hx('55604f'), 'V4': hx('737a62'),
            'A0': hx('3a2a1a'), 'A1': hx('5a4128'), 'A2': hx('7a5a36'), 'A3': hx('9c7a4c')})

BASE = {'K': 'K', 's': 'S2', 't': 'S3', 'u': 'S1', 'W': 'W', 'L': 'L', 'l': 'l', 'g': 'g', 'G': 'G', 'D': 'D',
        'y': 'Y2', 'Y': 'Y1', 'c': 'Y3'}

# Abbot Sabin: tall, burgundy cassock with gold trim, grey hair and short beard, stole with the three rings
ABBOT = (dict(BASE, **{'1': 'R3', '2': 'R2', '3': 'R1', '4': 'R0', 'o': 'Y2'}), [
    "........llll",
    ".......llttts",
    "......lltttsts",
    "......lltttKts",
    "......llttttsss",
    "......lltttssu",
    ".......lllltss",
    ".......llllll",
    "........llll",
    ".......2222222",
    "......12yyy2223",
    ".....122yoy22233",
    "....1222yyy222334",
    "....1222y2y2223334",
    "....1222yoy22233ss",
    "....1222y2y2223sts",
    "....1222y2y222333",
    "....1222yoy222334",
    "....1222y2y2223334",
    "....1222y2y2223334",
    "....1222yyy2223334",
    "....12222222222334",
    "....122222222223334",
    "....122222222223334",
    "...1222222222223334",
    "...1222222222223334",
    "...12222222222223334",
    "...12222222222223334",
    "...12222222222223334",
    "..122222222222223334",
    "..122222222222223334",
    "..1222222222222223334",
    "..1222222222222223334",
    "..1222222222222223334",
    ".12222222222222223334",
    ".12222222222222223334",
    ".yyyyyyyyyyyyyyyyyyyy",
    "...DD..........DD",
], False)

# Vedran: lean apostate, ragged grey-green cloak, close-cropped dark hair, scar, bundle of notes
VEDRAN = (dict(BASE, **{'1': 'V4', '2': 'V3', '3': 'V2', '4': 'V1', '5': 'V0', 'h': 'D', 'x': 'R1'}), [
    ".......hhhh",
    "......hhhhhh",
    ".....hhhhttt",
    ".....hhhttxts",
    ".....hhtttKts",
    "......htttttss",
    "......httttsu",
    ".......ussss",
    "........sss",
    "......2233333",
    ".....12233333344",
    "....1223333333344",
    "...12233333333344",
    "...12233333333344s",
    "...1223333333334WW",
    "...1223333333344WLW",
    "...1223333333344LWW",
    "...122333333334.ts",
    "...12233333333344",
    "...12233333333344",
    "..122333333333344",
    "..1223333333333444",
    "..12233.3333.33445",
    "..12.33..33...3.45",
], True)

# Gash: stout oil-seller, cap, big moustache, stained apron, oil can
GASH = (dict(BASE, **{'1': 'B4', '2': 'B3', '3': 'B2', '4': 'B1', 'a': 'A2', 'A': 'A3', 'n': 'A1', 'm': 'A0', 'h': 'M1', 'H': 'M2'}), [
    "......HHHHH",
    ".....HHHHHHH",
    "....hhhhhhhhhh",
    ".....ttttttts",
    ".....ttttKtts",
    ".....tttttttss",
    ".....tthhhhhs",
    "......hhhhhhu",
    ".......sssss",
    ".....2233333344",
    "....122333333344",
    "...12233333333344",
    "..1223aaaaaaaa344",
    "..1223aAAAAAAa344",
    "..1223aAAAnAAa34st",
    "..ss3aaAAAAAAaa3ss",
    "..st3aAAAAAmAAAa..",
    "...s.aAAAAAAAAAa",
    ".....aAAmAAAAAAa",
    ".....aAAAAAAAnAa",
    ".....aAAAAAAAAAa",
    ".....aaaaaaaaaaa",
], True)

GUARD = (dict(BASE, **{'1': 'R3', '2': 'R2', '3': 'R1', '4': 'R0', 'm': 'L', 'M': 'l', 'n': 'g'}), [
    ".......mmmm",
    "......mMMMMn",
    ".....mMMMMMMn",
    ".....mMMnnnnn",
    ".....mMntttKs",
    ".....mMntttss",
    ".....mMnntttu",
    "......nnnssss",
    ".....gggggggg",
    "....mgg22222gg",
    "...mgg2222222gg",
    "...mg22yyyy222gs",
    "...mg22y22y222gt",
    "...mg22yyyy222g",
    "...mg222222222g",
    "....g222y22222g",
    "....g222y22222g",
    "....g22yyy2222g",
    "....g222222222g",
    "....12222222224",
    "....12222222224",
    "....122222222244",
    "....1.2222222.44",
], True)

WOMAN = (dict(BASE, **{'1': 'B4', '2': 'B3', '3': 'B2', '4': 'B1', 'h': 'M1', 'H': 'M3', 'r': 'R2', 'R': 'R1', 'b': 'M2'}), [
    "......rrrr",
    ".....rrrrrr",
    "....rrrhttt",
    "....rrhtttts",
    "....rRhttKts",
    "....rRhttttss",
    "....rRRhtttsu",
    "....rRRR.sss",
    "...rrRRRrrrr",
    "...rRRRRRRRRr",
    "..rRR23333RRR",
    "..rR2233333Rr",
    "...12233333344s",
    "...122333333bbs",
    "...12233333bbbb",
    "...1223333bbbbb",
    "...12233333bbb",
    "..1223333333344",
    "..1223333333344",
    "..12233333333344",
    "..12233333333344",
    ".122333333333344",
    ".122333333333344",
    ".1223333333333344",
    ".1223333333333344",
    ".1223333333333444",
    ".4444444444444444",
    "...DD.......DD",
], False)

CHILD = (dict(BASE, **{'1': 'A3', '2': 'A2', '3': 'A1', '4': 'A0', 'h': 'R1', 'H': 'R2'}), [
    "....hhhh",
    "...hHHhhh",
    "...hhhtttt",
    "...hhttKts",
    "....htttss",
    ".....tsss",
    "...12233334",
    "..1223333344",
    "..s22333334s",
    "..t22333334t",
    "...2233333",
    "...22333334",
], True)

OLDMAN = (dict(BASE, **{'1': 'M4', '2': 'M3', '3': 'M2', '4': 'M1', '5': 'M0'}), [
    "",
    "",
    "",
    "",
    ".........WWW",
    "........WtttW",
    "........Wttttt",
    "........WttKts",
    "........WWtttss",
    ".........WWWss",
    ".........WWWW",
    "......12233333",
    ".....1223333333",
    "....12233333333s",
    "....1223333333334ts",
    "....122333333333.us",
    "....1223333333333",
    "....12233333333334",
    "....12233333333334",
    "...122333333333334",
    "...122333333333334",
    "...122333333333334",
    "...1223333333333344",
    "...1223333333333344",
    "...1223333333333344",
    "..12233333333333344",
    "..12233333333333344",
    "..12233333333333445",
    "..44444444444444455",
    "....DD.......DD",
], False)

def detail(name, a):
    P = lambda k: PAL[k]
    if name == 'gash':
        a[5, 6:12] = P('M1')               # moustache shadow line
        a[13:15, 15:17] = P('G'); a[12, 15:17] = P('l')
    if name == 'vedran':
        for y in range(10, 22, 3): a[y, 6] = P('V1')
        a[3, 9] = P('R2')                  # old scar
    if name == 'abbot':
        a[10, 6:14] = P('Y1')              # collar trim
    return a

def make(name, spec, breathe=0, nod=0, front=0, back=0, lift_f=0, lift_b=0, bob=0, extra=None):
    cmap, rows, legs = spec
    W, H = 32, 48
    rows = [r for r in rows]
    gw = max(len(r) for r in rows) + 1
    a = detail(name, shade_pass(grid(rows, cmap, gw, len(rows))))
    if breathe: a[1:9] = a[0:8].copy(); a[0] = 0
    if nod: a[1:9, 4:16] = a[0:8, 4:16].copy(); a[0, 4:16] = 0
    im = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(im)
    ground = H - 3
    if legs:
        top = ground - len(rows) - (6 if name == 'child' else 13) + 1 - bob
        hipy = top + len(rows) - 1
        lw = 2 if name in ('vedran', 'child') else 3
        for hx_, off, lift, col in ((8, back, lift_b, 'D' if name != 'guard' else 'G'), (11, front, lift_f, 'G' if name != 'guard' else 'g')):
            fx = hx_ + off; kx = (hx_ + fx) / 2 + 1 + lift // 2; ky = (hipy + ground) / 2
            d.line([hx_, hipy, kx, ky], fill=PAL[col], width=lw); d.line([kx, ky, fx, ground - 2 - lift], fill=PAL[col], width=lw)
            d.rectangle([fx - 1, ground - 2 - lift, fx + 2, ground - lift], fill=PAL['K' if name == 'guard' else 'M0'])
    else:
        top = ground - len(rows) + 1 - bob
    im.alpha_composite(Image.fromarray(a), (4, top))
    d = ImageDraw.Draw(im)
    if name == 'guard':   # halberd
        d.line([21, top - 6, 21, ground], fill=PAL['M2'], width=1)
        d.polygon([(21, top - 10), (24, top - 4), (21, top - 2)], fill=PAL['L']); d.polygon([(21, top - 4), (17, top - 6), (17, top)], fill=PAL['l'])
    if name == 'oldman':  # cane
        d.line([24, top + 15, 25, ground], fill=PAL['M3'])
    if name == 'gash':    # oil can in the back hand
        d.rectangle([3, top + 18, 7, top + 24], fill=PAL['G']); d.line([3, top + 18, 7, top + 18], fill=PAL['l']); d.line([7, top + 19, 9, top + 17], fill=PAL['g'])
    if name == 'woman':   # basket on the arm
        d.rectangle([17, top + 16, 23, top + 20], fill=PAL['A2']); d.arc([17, top + 12, 23, top + 20], 180, 360, fill=PAL['A1'])
        d.point((19, top + 15), fill=PAL['O1']); d.point((21, top + 15), fill=PAL['W'])
    return outline(im)

WALK = [(4, -4, 0, 0, 0), (2, -2, 0, 2, 0), (0, 0, 0, 3, 1), (-2, 2, 0, 2, 0),
        (-4, 4, 0, 0, 0), (-2, 2, 2, 0, 0), (0, 0, 3, 0, 1), (2, -2, 2, 0, 0)]

CHARS = {'abbot': ABBOT, 'vedran': VEDRAN, 'gash': GASH, 'court_guard': GUARD,
         'villager_woman': WOMAN, 'villager_child': CHILD, 'villager_old': OLDMAN}

def sheets(out):
    res = {}
    for cid, spec in CHARS.items():
        name = cid.replace('villager_', '').replace('court_', '').replace('old', 'oldman') if cid != 'villager_old' else 'oldman'
        name = {'abbot': 'abbot', 'vedran': 'vedran', 'gash': 'gash', 'court_guard': 'guard', 'villager_woman': 'woman', 'villager_child': 'child', 'villager_old': 'oldman'}[cid]
        anims = {'idle': ([make(name, spec), make(name, spec), make(name, spec, breathe=1), make(name, spec, breathe=1)], 3, True),
                 'talk': ([make(name, spec), make(name, spec, nod=1)], 4, True)}
        if spec[2] and name != 'guard':
            anims['walk'] = ([make(name, spec, front=f, back=b, lift_f=lf, lift_b=lb, bob=bo) for f, b, lf, lb, bo in WALK], 10, True)
        write_sheet(anims, 32, 48, [13, 46], f'{out}/npc/{cid}/{cid}')
        res[cid] = anims['idle'][0][0]
    return res

if __name__ == '__main__':
    out = sys.argv[1]
    res = sheets(out)
    bg = Image.new('RGBA', (34 * len(res) + 4, 52), PAL['B2'])
    for i, im in enumerate(res.values()): bg.alpha_composite(im, (4 + i * 34, 2))
    bg.resize((bg.width * 6, bg.height * 6), Image.NEAREST).save('npc2_preview.png')

def auto_portrait(fr, scale=3, mask=True):
    from pix import canvas
    a = np.array(fr)[..., 3] > 0
    if mask: a[:, 19:] = False              # ignore halberds / canes on the front side
    ys = np.where(a.any(1))[0]; y0 = ys[0]
    xs = np.where(a[y0:y0 + 8].any(0))[0]; cx = (xs[0] + xs[-1]) // 2 + 1
    box = (cx - 10, max(0, y0 - 2), cx + 10, max(0, y0 - 2) + 19)
    head = fr.crop(box).resize((20 * scale, 19 * scale), Image.NEAREST)
    im = canvas(64, 64); d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 63, 63], fill=PAL['K']); d.rectangle([2, 2, 61, 61], fill=PAL['B1'])
    g = np.array(im).astype(np.float32); yy = np.arange(64)[:, None]
    g[2:62, 2:62, :3] *= (1 - yy[2:62] / 64 * 0.5)[..., None]; im = Image.fromarray(g.astype(np.uint8))
    im.alpha_composite(head, (2, 64 - head.height - 2))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 63, 63], outline=PAL['Y1']); d.rectangle([1, 1, 62, 62], outline=PAL['Y0'])
    return im

def portraits(out):
    os.makedirs(f'{out}/ui', exist_ok=True)
    for cid, spec in CHARS.items():
        name = {'abbot': 'abbot', 'vedran': 'vedran', 'gash': 'gash', 'court_guard': 'guard', 'villager_woman': 'woman', 'villager_child': 'child', 'villager_old': 'oldman'}[cid]
        fr = make(name, spec)
        if name == 'guard':  # crop without the halberd blade dominating
            pass
        auto_portrait(fr).save(f'{out}/ui/portrait_{cid}.png')

def all_portraits(out):
    from npc import keeper_frame, tessa_frame
    from hero_rig import pose as hpose
    portraits(out)
    auto_portrait(keeper_frame()).save(f'{out}/ui/portrait_keeper.png')
    auto_portrait(tessa_frame()).save(f'{out}/ui/portrait_tessa.png')
    auto_portrait(hpose(phase=0.8, staff=None), mask=False).save(f'{out}/ui/portrait_traveler.png')

if __name__ == '__main__' and len(sys.argv) > 2 and sys.argv[2] == 'portraits':
    all_portraits(sys.argv[1])
