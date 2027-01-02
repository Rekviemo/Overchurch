"""All NPCs redrawn on the folk rig at hero scale (64x72, pivot [30,70]). Same ids and animation names as before.
usage: python3 people.py <out_sprites_dir>"""
import os, sys
import numpy as np
from PIL import Image
from pix import PAL, hx
from folk import figure, walk, FW, FH, PX, GY
from mech import write_sheet

for k, v in {'V0': '1b211e', 'V1': '29322c', 'V2': '3b463c', 'V3': '55604f', 'V4': '737a62',
             'A0': '3a2a1a', 'A1': '5a4128', 'A2': '7a5a36', 'A3': '9c7a4c'}.items():
    PAL.setdefault(k, hx(v))

SPECS = {
    'keeper': dict(coat=('B1', 'B2', 'B4'), robe=2, head='bald', hair=('L', 'W'), beard='W', beard_len=5, stoop=14, height=0.95,
                   belt='Y1', extras=['wide_sleeves'], item='cane', boots=('M0', 'M1')),
    'tessa': dict(coat=('R0', 'R1', 'R3'), legs=('M0', 'M1'), robe=1, head='hair', hair=('R1', 'R2'), long_hair=True, bun=True,
                  extras=['apron'], apron='A2', belt='A1', item='lantern', height=0.95, bulk=5),
    'abbot': dict(coat=('R0', 'R2', 'R3'), robe=2, head='hair', hair=('l', 'L'), beard='l', height=1.05, bulk=7,
                  extras=['stole', 'wide_sleeves'], hem='Y1', item='book'),
    'vedran': dict(coat=('V1', 'V2', 'V4'), legs=('D', 'G'), robe=1, head='hair', hair=('D', 'G'), height=1.0, bulk=5,
                   extras=['cape', 'satchel'], cape='V1', item='notes'),
    'gash': dict(coat=('B1', 'B2', 'B4'), legs=('M0', 'M1'), robe=0, head='cap', capc=('M1', 'M3'), hair=('M1', 'M2'), moustache='M1',
                 height=0.92, bulk=8, extras=['apron'], apron='A2', belt='A0', item='oilcan'),
    'court_guard': dict(coat=('R0', 'R1', 'R3'), legs=('D', 'G'), boots=('K', 'D'), robe=1, head='helm', hair=('D', 'G'), height=1.05, bulk=7,
                        mantle='l', belt='Y0', extras=['sash'], sash='Y1', item='halberd', gloves='G'),
    'villager_woman': dict(coat=('B1', 'B2', 'B4'), robe=2, head='scarf', scarfc=('R1', 'R2'), height=0.92, bulk=5, belt='M2',
                           extras=['apron'], apron='W', item='basket'),
    'villager_child': dict(coat=('A0', 'A1', 'A3'), legs=('M0', 'M1'), robe=0, head='hair', hair=('R1', 'R2'), height=0.62, bulk=4, belt='M1'),
    'villager_old': dict(coat=('M1', 'M2', 'M4'), legs=('M0', 'M1'), robe=1, head='bald', hair=('l', 'L'), beard='L', stoop=18, height=0.9, bulk=6, item='cane'),
    'noema': dict(coat=('B1', 'B2', 'B3'), robe=2, head='scarf', scarfc=('g', 'l'), skin=('S2', 'S3', 'W'), height=0.95, bulk=5, belt='A1',
                  extras=['wide_sleeves'], item='magnifier'),
    'ivel': dict(coat=('V1', 'V3', 'V4'), robe=2, head='hat', hatc=('Y1', 'Y3'), hair=('l', 'L'), height=0.95, bulk=6, belt='A1',
                 extras=['apron'], apron='A2', item='shears', flare=6),
}

def sheet(cid, s):
    base = dict(fa=(14, -30), ba=(-6, -8))
    idle = [figure(s, **base), figure(s, **base, bob=0), figure(s, **dict(base, bob=1)), figure(s, **dict(base, bob=1))]
    if cid == 'keeper' or cid == 'villager_old':
        idle = [figure(s, fa=(18, -10), ba=(-6, -8), bob=b) for b in (0, 0, 1, 1)]
    talk = [figure(s, fa=(30, -50), ba=(-6, -8), mouth=True), figure(s, fa=(40, -70), ba=(-6, -8), nod=1)]
    anims = {'idle': (idle, 3, True), 'talk': (talk, 4, True)}
    if cid == 'noema':
        anims['idle'] = ([figure(s, fa=(14, -30), ba=(-6, -8)), figure(s, fa=(14, -30), ba=(-6, -8), bob=1),
                          figure(s, fa=(60, -110), ba=(-6, -8)), figure(s, fa=(60, -110), ba=(-6, -8), bob=1)], 3, True)
        s2 = dict(s, item=None)
        anims['idle_pages'] = ([figure(s2, fa=(50, -60)), figure(s2, fa=(60, -80)), figure(s2, fa=(50, -60)), figure(s2, fa=(40, -50))], 4, True)
    if cid == 'ivel':
        anims['idle'] = ([figure(s, fa=(80, -70 + k * 6), ba=(-6, -8)) for k in range(4)], 3, True)
        s2 = dict(s, item='leaf')
        anims['idle_after'] = ([figure(s2, fa=(40, -50), bob=b) for b in (0, 0, 1, 1)], 3, True)
    w = walk(8, 18 if s.get('height', 1) > 0.8 else 14, 16)
    anims['walk'] = ([figure(s, **p) for p in w], 9, True)
    write_sheet(anims, FW, FH, [PX, GY + 1], f'{OUT}/npc/{cid}/{cid}')
    return idle[0]

if __name__ == '__main__':
    OUT = sys.argv[1]
    firsts = {}
    for cid, s in SPECS.items():
        os.makedirs(f'{OUT}/npc/{cid}', exist_ok=True); firsts[cid] = sheet(cid, s)
    from npc2 import auto_portrait
    os.makedirs(f'{OUT}/ui', exist_ok=True)
    pid = {'villager_woman': 'villager_woman', 'villager_child': 'villager_child', 'villager_old': 'villager_old'}
    for cid, fr in firsts.items():
        # portrait from a staff/item-less render, so held objects don't crowd the face
        f2 = figure(dict(SPECS[cid], item=None), fa=(14, -30), ba=(-6, -8))
        auto_portrait(f2, mask=False).save(f'{OUT}/ui/portrait_{cid}.png')
    bg = Image.new('RGBA', (FW * len(firsts), FH), PAL['B2'])
    for i, im in enumerate(firsts.values()): bg.alpha_composite(im, (i * FW, 0))
    bg.resize((bg.width * 3, bg.height * 3), Image.NEAREST).save('/tmp/people.png')
